import AppKit
import SwiftUI

final class MenuBarUIModel: ObservableObject {
    @Published var query: String = ""
}

public struct MenuBarView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow

    @StateObject private var ui = MenuBarUIModel()
    @FocusState private var searchFocused: Bool

    public init(state: AppState) {
        self.state = state
    }

    private var results: [CivitasPerson] {
        (try? state.db.listPeople(search: ui.query)) ?? []
    }

    public var body: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Cari cepat nama atau NPM...", text: $ui.query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                if !ui.query.isEmpty {
                    Button {
                        ui.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.12)))

            if results.isEmpty {
                ContentUnavailableView(
                    "Tidak Ada Hasil",
                    systemImage: "person.slash",
                    description: Text("Coba kata kunci lain atau tambah data dari Jendela Utama.")
                )
                .frame(height: 180)
            } else {
                List(results.prefix(25)) { p in
                    ZStack {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {
                                state.resetFilters()
                                state.selectedPersonIDs = [p.id]
                                focusOrOpenMainWindow()
                            }
                            .help("Klik area kosong untuk membuka detail di Jendela Utama")

                        HStack(spacing: 8) {
                            Button {
                                state.copyToClipboard(p.nama, label: "Nama")
                            } label: {
                                Text(p.nama)
                                    .font(.callout.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .multilineTextAlignment(.leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .layoutPriority(1)
                            .help("Klik untuk menyalin Nama")

                            Spacer(minLength: 8)

                            if !p.npm.isEmpty {
                                Button {
                                    state.copyToClipboard(p.npm, label: p.peran == .dosen ? "NIP" : "NPM")
                                } label: {
                                    Text(p.npm)
                                        .font(.callout.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: true, vertical: false)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .layoutPriority(1)
                                .help("Klik untuk menyalin \(p.peran == .dosen ? "NIP" : "NPM")")
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .listStyle(.plain)
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            Divider()

            HStack {
                if let toast = state.toastMessage {
                    Text(toast)
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                } else {
                    Text("\(results.count) data")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Buka Jendela Utama") {
                    focusOrOpenMainWindow()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("Keluar") {
                    NSApp.terminate(nil)
                }
                .controlSize(.small)
            }
        }
        .padding(12)
        .frame(width: 370)
        .onAppear {
            searchFocused = true
        }
    }

    private func focusOrOpenMainWindow() {
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }
        if let existing = NSApp.windows.first(where: {
            $0.canBecomeMain && ($0.title == "Database Civitas UPN" || ($0.identifier?.rawValue.contains("main") ?? false))
        }) {
            if existing.isMiniaturized {
                existing.deminiaturize(nil)
            }
            existing.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}
