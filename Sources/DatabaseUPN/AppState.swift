import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
public final class AppState: ObservableObject {
    public let db: DatabaseManager

    @Published public var people: [CivitasPerson] = []

    @Published public var searchQuery: String = "" {
        didSet { reloadPeople() }
    }
    @Published public var filterPeran: Peran? = nil {
        didSet { reloadPeople() }
    }
    @Published public var filterProdi: String = "" {
        didSet { reloadPeople() }
    }
    @Published public var filterAngkatan: String = "" {
        didSet { reloadPeople() }
    }
    @Published public var sortBy: SortField = .nama {
        didSet { reloadPeople() }
    }
    @Published public var ascending: Bool = true {
        didSet { reloadPeople() }
    }

    @Published public var selectedPersonIDs: Set<Int64> = []
    @Published public var sidebarDensity: SidebarDensity = .nyaman
    @Published public var requestBulkDelete: Bool = false
    @Published public var pendingFileImport: FileImportPayload? = nil
    @Published public var toastMessage: String? = nil
    @Published public var errorMessage: String? = nil

    public var availableProdi: [String] = []
    public var availableFakultas: [String] = []
    public var availableAngkatan: [String] = []

    private var toastTask: Task<Void, Never>?

    public init() {
        do {
            self.db = try DatabaseManager()
            refreshAll()
        } catch {
            fatalError("Gagal inisialisasi database SQLite: \(error.localizedDescription)")
        }
    }

    public var selectedPerson: CivitasPerson? {
        guard selectedPersonIDs.count == 1, let id = selectedPersonIDs.first else { return nil }
        return people.first(where: { $0.id == id })
    }

    public var selectedPeople: [CivitasPerson] {
        people.filter { selectedPersonIDs.contains($0.id) }
    }

    public func refreshAll() {
        do {
            availableProdi = try db.distinctValues(for: "prodi")
            availableFakultas = try db.distinctValues(for: "fakultas")
            availableAngkatan = try db.distinctValues(for: "angkatan")
            reloadPeople()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func reloadPeople() {
        do {
            people = try db.listPeople(
                search: searchQuery,
                peran: filterPeran,
                prodi: filterProdi,
                angkatan: filterAngkatan,
                sortBy: sortBy,
                ascending: ascending
            )
            let validIDs = Set(people.map(\.id))
            selectedPersonIDs = selectedPersonIDs.intersection(validIDs)
            if selectedPersonIDs.isEmpty, let firstID = people.first?.id {
                selectedPersonIDs = [firstID]
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func resetFilters() {
        searchQuery = ""
        filterPeran = nil
        filterProdi = ""
        filterAngkatan = ""
        sortBy = .nama
        ascending = true
    }

    public func copyToClipboard(_ value: String, label: String = "Teks") {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(trimmed, forType: .string)
        showToast("✔ \(label) disalin")
    }

    public func formattedSummary(for p: CivitasPerson) -> String {
        var lines: [String] = []
        lines.append("Peran: \(p.peran.rawValue)")
        if !p.npm.isEmpty { lines.append("\(p.peran == .dosen ? "NIP" : "NPM"): \(p.npm)") }
        lines.append("Nama: \(p.nama)")
        if let jk = p.jenisKelamin { lines.append("Jenis Kelamin: \(jk.rawValue)") }
        if !p.tanggalLahir.isEmpty { lines.append("Tanggal Lahir: \(p.tanggalLahir)") }
        if p.peran == .mahasiswa {
            if !p.prodi.isEmpty { lines.append("Prodi: \(p.prodi)") }
            if !p.fakultas.isEmpty { lines.append("Fakultas: \(p.fakultas)") }
            if !p.angkatan.isEmpty { lines.append("Angkatan: \(p.angkatan)") }
        }
        if !p.noHp.isEmpty { lines.append("WhatsApp: \(p.noHp)") }
        if !p.emailUpn.isEmpty { lines.append("Email UPN: \(p.emailUpn)") }
        for (idx, e) in p.emails.enumerated() {
            let lbl = e.label.isEmpty ? "Email \(idx + 1)" : "Email (\(e.label))"
            lines.append("\(lbl): \(e.address)")
        }
        for (idx, a) in p.addresses.enumerated() {
            let lbl = a.label.isEmpty ? "Alamat \(idx + 1)" : "Alamat (\(a.label))"
            lines.append("\(lbl): \(a.address)")
        }
        if !p.sosialIg.isEmpty { lines.append("Instagram: \(p.sosialIg)") }
        if !p.sosialTiktok.isEmpty { lines.append("TikTok: \(p.sosialTiktok)") }
        if !p.sosialLinkedin.isEmpty { lines.append("LinkedIn: \(p.sosialLinkedin)") }
        if !p.tags.isEmpty { lines.append("Tags: \(p.tags)") }
        if !p.catatan.isEmpty { lines.append("Catatan: \(p.catatan)") }
        for (k, v) in p.extraData.sorted(by: { $0.key < $1.key }) where !v.isEmpty {
            lines.append("\(k): \(v)")
        }
        return lines.joined(separator: "\n")
    }

    public func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled {
                toastMessage = nil
            }
        }
    }

    public func deleteSelectedPeople() {
        let ids = Array(selectedPersonIDs)
        guard !ids.isEmpty else { return }
        do {
            for id in ids {
                try db.deletePerson(id: id)
            }
            selectedPersonIDs.removeAll()
            refreshAll()
            showToast("✔ \(ids.count) data dihapus")
        } catch {
            errorMessage = "Gagal menghapus data: \(error.localizedDescription)"
        }
    }

    // MARK: - File Panels (Import / Export / Backup / Restore)

    public func exportPanel(asXLSX: Bool) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = asXLSX ? "civitas_upn.xlsx" : "civitas_upn.csv"
        panel.allowedContentTypes = [asXLSX ? UTType(filenameExtension: "xlsx") ?? .data : .commaSeparatedText]
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            if asXLSX {
                try IOHandler.exportXLSX(people: people, to: url)
            } else {
                try IOHandler.exportCSV(people: people, to: url)
            }
            showToast("✔ Export berhasil")
        } catch {
            errorMessage = "Gagal export: \(error.localizedDescription)"
        }
    }

    public func importFromFilePanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.commaSeparatedText, UTType(filenameExtension: "xlsx") ?? .data]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let rows = try IOHandler.readRowsFromFile(url: url)
            guard !rows.isEmpty else {
                errorMessage = "File kosong."
                return
            }
            pendingFileImport = FileImportPayload(fileName: url.lastPathComponent, rows: rows)
        } catch {
            errorMessage = "Gagal membaca file: \(error.localizedDescription)"
        }
    }

    public func backupPanel() {
        let panel = NSSavePanel()
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMdd_HHmmss"
        panel.nameFieldStringValue = "civitas_backup_\(fmt.string(from: Date())).db"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try db.backup(to: url)
            showToast("✔ Backup disimpan")
        } catch {
            errorMessage = "Gagal backup: \(error.localizedDescription)"
        }
    }

    public func restorePanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try db.restore(from: url)
            refreshAll()
            showToast("✔ Database dipulihkan")
        } catch {
            errorMessage = "Gagal restore: \(error.localizedDescription)"
        }
    }
}
