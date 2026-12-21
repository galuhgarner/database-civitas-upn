import SwiftUI

@main
struct DatabaseUPNApp: App {
    @StateObject private var state = AppState()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup("Database Civitas UPN", id: "main") {
            MainWindowView(state: state)
                .frame(minWidth: 820, minHeight: 540)
        }
        .defaultSize(width: 980, height: 640)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Window") {
                    openWindow(id: "main")
                }
                .keyboardShortcut("n", modifiers: .command)

                Divider()
                Button("Import dari File") {
                    state.importFromFilePanel()
                }
                .keyboardShortcut("i", modifiers: .command)

                Menu("Export Data") {
                    Button("Export ke Excel") { state.exportPanel(asXLSX: true) }
                    Button("Export ke CSV") { state.exportPanel(asXLSX: false) }
                }

                Divider()
                Button("Backup Database (.db)...") { state.backupPanel() }
                Button("Restore Database (.db)...") { state.restorePanel() }
            }

            CommandGroup(after: .pasteboard) {
                Divider()
                Button(
                    state.selectedPersonIDs.count > 1
                    ? "Hapus \(state.selectedPersonIDs.count) Data Terpilih"
                    : "Hapus Data Terpilih"
                ) {
                    state.requestBulkDelete = true
                }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(state.selectedPersonIDs.isEmpty)
            }

            CommandGroup(after: .sidebar) {
                Menu("Tampilan Daftar") {
                    ForEach(SidebarDensity.allCases) { mode in
                        Button(mode.rawValue) { state.sidebarDensity = mode }
                    }
                }
                Divider()
                Menu("Filter Program Studi") {
                    Button("Semua Prodi") { state.filterProdi = "" }
                    ForEach(state.availableProdi, id: \.self) { p in
                        Button(p) { state.filterProdi = p }
                    }
                }
                Menu("Filter Angkatan") {
                    Button("Semua Angkatan") { state.filterAngkatan = "" }
                    ForEach(state.availableAngkatan, id: \.self) { a in
                        Button(a) { state.filterAngkatan = a }
                    }
                }
                Menu("Urutkan Berdasarkan") {
                    ForEach(SortField.allCases) { field in
                        Button(field.rawValue) {
                            if state.sortBy == field {
                                state.ascending.toggle()
                            } else {
                                state.sortBy = field
                                state.ascending = true
                            }
                        }
                    }
                }
                Button("Reset Semua Filter") { state.resetFilters() }
                Divider()
            }
        }

        MenuBarExtra("Civitas UPN", systemImage: "person.text.rectangle") {
            MenuBarView(state: state)
        }
        .menuBarExtraStyle(.window)
    }
}
