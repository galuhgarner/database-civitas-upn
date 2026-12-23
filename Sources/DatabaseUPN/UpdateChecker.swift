import AppKit
import Foundation
import SwiftUI

public struct GitHubRelease: Decodable {
    public let tagName: String
    public let name: String?
    public let body: String?
    public let htmlUrl: String
    public let assets: [Asset]

    public struct Asset: Decodable {
        public let name: String
        public let browserDownloadUrl: String

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadUrl = "browser_download_url"
        }
    }

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlUrl = "html_url"
        case assets
    }
}

@MainActor
public final class UpdateChecker: ObservableObject {
    @Published public var isChecking = false
    @Published public var isInstalling = false
    @Published public var showUpdateSheet = false
    @Published public var githubRepo: String {
        didSet {
            UserDefaults.standard.set(githubRepo, forKey: "GitHubUpdateRepo")
        }
    }
    @Published public var statusMessage: String = ""
    @Published public var availableRelease: GitHubRelease? = nil
    @Published public var isUpdateAvailable = false

    public var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    public init() {
        let saved = UserDefaults.standard.string(forKey: "GitHubUpdateRepo") ?? ""
        let plistRepo = Bundle.main.infoDictionary?["GitHubRepo"] as? String ?? ""
        self.githubRepo = saved.isEmpty ? plistRepo : saved
    }

    public func openCheckWindow() {
        showUpdateSheet = true
        if !githubRepo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Task { await checkForUpdates() }
        }
    }

    public func checkForUpdates() async {
        let repo = githubRepo
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "https://github.com/", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard repo.contains("/"), !repo.isEmpty else {
            statusMessage = "Masukkan nama repository GitHub (contoh: username/database-civitas-upn)."
            isUpdateAvailable = false
            availableRelease = nil
            return
        }

        isChecking = true
        statusMessage = "Memeriksa pembaruan..."
        availableRelease = nil
        isUpdateAvailable = false

        defer { isChecking = false }

        guard let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else {
            statusMessage = "URL repository tidak valid."
            return
        }

        var req = URLRequest(url: url)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.timeoutInterval = 12

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                statusMessage = http.statusCode == 404
                    ? "Belum ada rilis (Release) ditemukan di repository '\(repo)'."
                    : "Gagal memeriksa pembaruan (HTTP \(http.statusCode))."
                return
            }

            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            let remoteVer = release.tagName.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
            availableRelease = release

            if Self.isVersion(remoteVer, newerThan: currentVersion) {
                isUpdateAvailable = true
                statusMessage = "Versi baru tersedia: v\(remoteVer) (saat ini: v\(currentVersion))."
            } else {
                isUpdateAvailable = false
                statusMessage = "Kamu sudah menggunakan versi terbaru (v\(currentVersion))."
            }
        } catch {
            statusMessage = "Tidak dapat terhubung ke internet untuk memeriksa pembaruan."
        }
    }

    public func installUpdateAndRestart() async {
        guard let release = availableRelease else { return }
        guard let dmgAsset = release.assets.first(where: { $0.name.lowercased().hasSuffix(".dmg") }),
              let dmgURL = URL(string: dmgAsset.browserDownloadUrl) else {
            if let url = URL(string: release.htmlUrl) {
                NSWorkspace.shared.open(url)
            }
            return
        }

        isInstalling = true
        statusMessage = "Mengunduh pembaruan..."

        let uuid = UUID().uuidString
        let tempDMG = URL(fileURLWithPath: "/tmp/DatabaseUPN_update_\(uuid).dmg")
        let mountDir = URL(fileURLWithPath: "/tmp/DatabaseUPN_mnt_\(uuid)")

        do {
            let (downloadedURL, response) = try await URLSession.shared.download(from: dmgURL)
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                statusMessage = "Gagal mengunduh update (HTTP \(http.statusCode))."
                isInstalling = false
                return
            }

            try? FileManager.default.removeItem(at: tempDMG)
            try FileManager.default.moveItem(at: downloadedURL, to: tempDMG)

            statusMessage = "Menyiapkan instalasi..."
            try FileManager.default.createDirectory(at: mountDir, withIntermediateDirectories: true)

            let attach = Process()
            attach.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
            attach.arguments = ["attach", tempDMG.path, "-nobrowse", "-readonly", "-mountpoint", mountDir.path]
            try attach.run()
            attach.waitUntilExit()

            let stagedApp = mountDir.appendingPathComponent("Database Civitas UPN.app")
            guard attach.terminationStatus == 0,
                  FileManager.default.fileExists(atPath: stagedApp.path) else {
                try? FileManager.default.removeItem(at: tempDMG)
                statusMessage = "Gagal membuka paket pembaruan (.dmg)."
                isInstalling = false
                return
            }

            let bundleURL = Bundle.main.bundleURL
            let targetAppPath = bundleURL.pathExtension == "app"
                ? bundleURL.path
                : "/Applications/Database Civitas UPN.app"

            let pid = ProcessInfo.processInfo.processIdentifier
            let script = """
            while kill -0 \(pid) 2>/dev/null; do sleep 0.2; done
            rm -rf "\(targetAppPath)"
            ditto "\(stagedApp.path)" "\(targetAppPath)"
            hdiutil detach "\(mountDir.path)" -quiet >/dev/null 2>&1 || true
            rm -f "\(tempDMG.path)"
            rmdir "\(mountDir.path)" 2>/dev/null || true
            open "\(targetAppPath)"
            """

            let updater = Process()
            updater.executableURL = URL(fileURLWithPath: "/bin/zsh")
            updater.arguments = ["-c", script]
            try updater.run()

            NSApp.terminate(nil)
        } catch {
            try? FileManager.default.removeItem(at: tempDMG)
            statusMessage = "Gagal memasang pembaruan: \(error.localizedDescription)"
            isInstalling = false
        }
    }

    public static func isVersion(_ a: String, newerThan b: String) -> Bool {
        let pa = a.split(separator: ".").compactMap { Int($0) }
        let pb = b.split(separator: ".").compactMap { Int($0) }
        let maxCount = max(pa.count, pb.count)
        for i in 0..<maxCount {
            let va = i < pa.count ? pa[i] : 0
            let vb = i < pb.count ? pb[i] : 0
            if va != vb { return va > vb }
        }
        return false
    }
}

public struct CheckUpdatesView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var checker: UpdateChecker

    public init(checker: UpdateChecker) {
        self.checker = checker
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Informasi Versi") {
                    LabeledContent("Versi Terpasang", value: "v\(checker.currentVersion)")
                    TextField("Repository GitHub", text: $checker.githubRepo, prompt: Text("username/nama-repo"))
                }

                Section("Status Pembaruan") {
                    if checker.isChecking || checker.isInstalling {
                        HStack(spacing: 10) {
                            ProgressView()
                                .controlSize(.small)
                            Text(checker.statusMessage.isEmpty ? "Memeriksa pembaruan..." : checker.statusMessage)
                                .foregroundStyle(.secondary)
                        }
                    } else if !checker.statusMessage.isEmpty {
                        Text(checker.statusMessage)
                            .foregroundStyle(checker.isUpdateAvailable ? .green : .primary)
                    } else {
                        Text("Klik 'Periksa Sekarang' untuk mengecek versi terbaru.")
                            .foregroundStyle(.secondary)
                    }

                    if let rel = checker.availableRelease, checker.isUpdateAvailable,
                       let notes = rel.body, !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(notes)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Check for Updates")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Tutup") { dismiss() }
                        .disabled(checker.isInstalling)
                }
                ToolbarItemGroup(placement: .confirmationAction) {
                    if checker.isUpdateAvailable {
                        Button("Install Update & Restart") {
                            Task { await checker.installUpdateAndRestart() }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(checker.isInstalling)
                    } else {
                        Button("Periksa Sekarang") {
                            Task { await checker.checkForUpdates() }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(checker.isChecking)
                    }
                }
            }
        }
        .frame(width: 460, height: 330)
    }
}
