import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var observers: [Any] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let nc = NotificationCenter.default
        observers.append(
            nc.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { [weak self] notif in
                guard let closingWindow = notif.object as? NSWindow,
                      self?.isMainAppWindow(closingWindow) == true else { return }
                DispatchQueue.main.async {
                    self?.syncDockVisibility(excluding: closingWindow)
                }
            }
        )
        observers.append(
            nc.addObserver(forName: NSWindow.didBecomeMainNotification, object: nil, queue: .main) { [weak self] notif in
                guard let win = notif.object as? NSWindow,
                      self?.isMainAppWindow(win) == true else { return }
                if NSApp.activationPolicy() != .regular {
                    NSApp.setActivationPolicy(.regular)
                }
            }
        )
    }

    private func isMainAppWindow(_ window: NSWindow) -> Bool {
        window.canBecomeMain && (
            window.title == "Database Civitas UPN" ||
            (window.identifier?.rawValue.contains("main") ?? false)
        )
    }

    private func syncDockVisibility(excluding closingWindow: NSWindow) {
        let hasOtherVisibleMain = NSApp.windows.contains { win in
            win !== closingWindow && win.isVisible && isMainAppWindow(win)
        }
        if !hasOtherVisibleMain {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}

@main
struct DatabaseUPNApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var state = AppState()
    @StateObject private var updateChecker = UpdateChecker()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup("Database Civitas UPN", id: "main") {
            MainWindowView(state: state)
                .frame(minWidth: 820, minHeight: 540)
                .sheet(isPresented: $updateChecker.showUpdateSheet) {
                    CheckUpdatesView(checker: updateChecker)
                }
        }
        .defaultSize(width: 980, height: 640)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates...") {
                    updateChecker.openCheckWindow()
                }
            }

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
