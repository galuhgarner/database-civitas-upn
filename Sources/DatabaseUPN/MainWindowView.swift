import AppKit
import SwiftUI
import UniformTypeIdentifiers

final class MainWindowUIModel: ObservableObject {
    @Published var showAddSheet = false
    @Published var editingPerson: CivitasPerson? = nil
    @Published var showPasteImport = false
    @Published var showBulkEdit = false
    @Published var showStats = false
    @Published var personToDelete: CivitasPerson? = nil
    @Published var importInfoAlert: String? = nil
    var keyMonitor: Any? = nil
}

public struct MainWindowView: View {
    @ObservedObject var state: AppState
    @StateObject private var ui = MainWindowUIModel()

    public init(state: AppState) {
        self.state = state
    }

    public var body: some View {
        NavigationSplitView {
            sidebarContent
        } detail: {
            if let person = state.selectedPerson {
                personDetail(person)
            } else if state.selectedPersonIDs.count > 1 {
                multiSelectDetail
            } else {
                ContentUnavailableView(
                    "Pilih Mahasiswa atau Dosen",
                    systemImage: "person.text.rectangle",
                    description: Text("Pilih salah satu nama di daftar kiri untuk melihat detail, atau tahan Cmd/Shift untuk memilih banyak data.")
                )
            }
        }
        .searchable(text: $state.searchQuery, prompt: "Cari nama, NPM, prodi, alamat, tag...")
        .navigationTitle("Database Civitas UPN")
        .navigationSubtitle("\(state.people.count) data")
        .toolbar { mainToolbar }
        .overlay(alignment: .bottom) {
            ToastOverlay(message: state.toastMessage)
                .animation(.easeInOut(duration: 0.2), value: state.toastMessage)
        }
        .sheet(isPresented: $ui.showAddSheet) {
            PersonFormView(state: state)
        }
        .sheet(item: $ui.editingPerson) { person in
            PersonFormView(state: state, person: person)
        }
        .sheet(isPresented: $ui.showPasteImport) {
            PasteImportView(state: state)
        }
        .sheet(item: $state.pendingFileImport) { payload in
            FileImportMappingView(state: state, payload: payload)
        }
        .sheet(isPresented: $ui.showBulkEdit) {
            BulkEditView(state: state, preselectedIDs: state.selectedPersonIDs)
        }
        .sheet(isPresented: $ui.showStats) {
            StatsView(state: state)
        }
        .alert("Hapus \(state.selectedPersonIDs.count) Data Terpilih?", isPresented: $state.requestBulkDelete) {
            Button("Batal", role: .cancel) { }
            Button("Hapus", role: .destructive) {
                state.deleteSelectedPeople()
            }
        } message: {
            Text("Yakin ingin menghapus \(state.selectedPersonIDs.count) data yang dipilih? Tindakan ini tidak dapat dibatalkan.")
        }
        .alert("Hapus Data?", isPresented: Binding(
            get: { ui.personToDelete != nil },
            set: { if !$0 { ui.personToDelete = nil } }
        )) {
            Button("Batal", role: .cancel) { ui.personToDelete = nil }
            Button("Hapus", role: .destructive) {
                if let p = ui.personToDelete {
                    try? state.db.deletePerson(id: p.id)
                    state.refreshAll()
                    state.showToast("✔ Data dihapus")
                }
                ui.personToDelete = nil
            }
        } message: {
            Text("Yakin ingin menghapus '\(ui.personToDelete?.nama ?? "")'? Tindakan ini tidak dapat dibatalkan.")
        }
        .alert("Informasi", isPresented: Binding(
            get: { state.errorMessage != nil },
            set: { if !$0 { state.errorMessage = nil } }
        )) {
            Button("OK") { state.errorMessage = nil }
        } message: {
            Text(state.errorMessage ?? "")
        }
        .onAppear {
            installKeyMonitor()
        }
        .onDisappear {
            if let monitor = ui.keyMonitor {
                NSEvent.removeMonitor(monitor)
                ui.keyMonitor = nil
            }
        }
    }

    private func installKeyMonitor() {
        guard ui.keyMonitor == nil else { return }
        ui.keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let isEscape = event.keyCode == 53
            let noSheets = NSApp.keyWindow?.sheets.isEmpty ?? true
            let notEditingText = !(NSApp.keyWindow?.firstResponder is NSTextView)
            if isEscape && noSheets && notEditingText && !state.selectedPersonIDs.isEmpty {
                state.selectedPersonIDs.removeAll()
                return nil
            }
            return event
        }
    }

    private var sidebarContent: some View {
        VStack(spacing: 0) {
            categoryBar
            Divider()
            if state.people.isEmpty {
                ContentUnavailableView(
                    state.searchQuery.isEmpty ? "Belum Ada Data" : "Tidak Ditemukan",
                    systemImage: state.searchQuery.isEmpty ? "person.crop.circle.badge.plus" : "magnifyingglass",
                    description: Text(
                        state.searchQuery.isEmpty
                        ? "Klik tombol + atau Tempel Teks untuk menambahkan data Mahasiswa atau Dosen UPN."
                        : "Coba ubah kata kunci pencarian atau reset filter."
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(state.people, selection: $state.selectedPersonIDs) { person in
                    personRow(person)
                        .tag(person.id)
                }
                .listStyle(.sidebar)
                .contentMargins(.top, 8, for: .scrollContent)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 380)
    }

    @ToolbarContentBuilder
    private var mainToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                ui.showAddSheet = true
            } label: {
                Label("Tambah", systemImage: "plus")
            }
            .help("Tambah Mahasiswa / Dosen")

            Button {
                ui.showPasteImport = true
            } label: {
                Label("Tempel Teks", systemImage: "doc.on.clipboard")
            }
            .help("Tambah / Import dari teks Excel atau CSV")

            Button {
                ui.showBulkEdit = true
            } label: {
                Label("Edit Massal", systemImage: "checklist")
            }
            .help("Edit Massal (Bulk Edit)")
            .disabled(state.people.isEmpty)

            Button {
                ui.showStats = true
            } label: {
                Label("Statistik", systemImage: "chart.bar")
            }
            .help("Statistik Ringkas")

            Menu {
                Menu("Tampilan Daftar") {
                    ForEach(SidebarDensity.allCases) { mode in
                        Button {
                            state.sidebarDensity = mode
                        } label: {
                            HStack {
                                Text(mode.rawValue)
                                if state.sidebarDensity == mode { Image(systemName: "checkmark") }
                            }
                        }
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
                Divider()
                Button("Reset Semua Filter") { state.resetFilters() }
            } label: {
                Label("Tampilan", systemImage: "line.3.horizontal.decrease.circle")
            }
            .help("Filter & Urutkan (View)")
        }
    }

    private var categoryBar: some View {
        Picker("", selection: $state.filterPeran) {
            Text("Semua").tag(Peran?.none)
            Text("Mahasiswa").tag(Peran?.some(.mahasiswa))
            Text("Dosen").tag(Peran?.some(.dosen))
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    private var multiSelectDetail: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.3.fill")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("\(state.selectedPersonIDs.count) Data Dipilih")
                .font(.title2.bold())
            Text("Kamu bisa langsung mengubah Program Studi, Fakultas, Angkatan, Tag, atau Kolom Tambahan secara massal untuk data yang dipilih.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            HStack(spacing: 12) {
                Button("Batal Pilih") {
                    state.selectedPersonIDs.removeAll()
                }
                Button(role: .destructive) {
                    state.requestBulkDelete = true
                } label: {
                    Label("Hapus (\(state.selectedPersonIDs.count))", systemImage: "trash")
                }
                Button {
                    ui.showBulkEdit = true
                } label: {
                    Label("Edit Massal (\(state.selectedPersonIDs.count))", systemImage: "checklist")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func personRow(_ person: CivitasPerson) -> some View {
        let isSelected = state.selectedPersonIDs.contains(person.id)
        return Group {
            if state.sidebarDensity == .padat {
                HStack(spacing: 8) {
                    Text(person.nama)
                        .font(.callout)
                        .lineLimit(1)
                    Spacer()
                    Text(person.npm.isEmpty ? "Dosen" : person.npm)
                        .font(.caption)
                        .foregroundStyle(isSelected ? Color.white.opacity(0.85) : .secondary)
                        .lineLimit(1)
                }
                .padding(.vertical, 1)
            } else {
                HStack(spacing: 10) {
                    Circle()
                        .fill(
                            isSelected
                            ? Color.white.opacity(0.25)
                            : (person.peran == .mahasiswa ? Color.accentColor.opacity(0.18) : Color.orange.opacity(0.18))
                        )
                        .frame(width: 32, height: 32)
                        .overlay {
                            Text(String(person.nama.prefix(1)).uppercased())
                                .font(.callout.bold())
                                .foregroundStyle(
                                    isSelected
                                    ? Color.white
                                    : (person.peran == .mahasiswa ? Color.accentColor : Color.orange)
                                )
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(person.nama)
                            .font(.body.weight(.medium))
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            Text(person.npm.isEmpty ? "Dosen" : person.npm)
                            if !person.prodi.isEmpty {
                                Text("• \(person.prodi)")
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func personDetail(_ p: CivitasPerson) -> some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Circle()
                        .fill(p.peran == .mahasiswa ? Color.accentColor.opacity(0.18) : Color.orange.opacity(0.18))
                        .frame(width: 52, height: 52)
                        .overlay {
                            Text(String(p.nama.prefix(1)).uppercased())
                                .font(.title2.bold())
                                .foregroundStyle(p.peran == .mahasiswa ? Color.accentColor : Color.orange)
                        }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(p.nama)
                            .font(.title2.bold())
                        if !p.npm.isEmpty {
                            Text("\(p.peran == .dosen ? "NIP" : "NPM"): \(p.npm)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    Button {
                        state.copyToClipboard(state.formattedSummary(for: p), label: "Ringkasan")
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .frame(width: 18, height: 18)
                    }
                    .help("Salin Semua")

                    Button {
                        ui.editingPerson = p
                    } label: {
                        Image(systemName: "pencil")
                            .frame(width: 18, height: 18)
                    }
                    .help("Edit Data")

                    Button(role: .destructive) {
                        ui.personToDelete = p
                    } label: {
                        Image(systemName: "trash")
                            .frame(width: 18, height: 18)
                    }
                    .help("Hapus Data")
                }
                .padding(.vertical, 4)
            }

            Section("Identitas & Akademik") {
                CopyableValueRow(label: "Nama Lengkap", value: p.nama, onCopy: state.copyToClipboard)
                if !p.npm.isEmpty {
                    CopyableValueRow(label: p.peran == .dosen ? "NIP" : "NPM", value: p.npm, onCopy: state.copyToClipboard)
                }
                if let jk = p.jenisKelamin {
                    CopyableValueRow(label: "Jenis Kelamin", value: jk.rawValue, onCopy: state.copyToClipboard)
                }
                if !p.tanggalLahir.isEmpty {
                    CopyableValueRow(label: "Tanggal Lahir", value: p.tanggalLahir, onCopy: state.copyToClipboard)
                }
                if p.peran == .mahasiswa {
                    if !p.prodi.isEmpty {
                        CopyableValueRow(label: "Program Studi", value: p.prodi, onCopy: state.copyToClipboard)
                    }
                    if !p.fakultas.isEmpty {
                        CopyableValueRow(label: "Fakultas", value: p.fakultas, onCopy: state.copyToClipboard)
                    }
                    if !p.angkatan.isEmpty {
                        CopyableValueRow(label: "Angkatan", value: p.angkatan, onCopy: state.copyToClipboard)
                    }
                }
            }

            if !p.noHp.isEmpty || !p.emailUpn.isEmpty || !p.emails.isEmpty {
                Section("Kontak & Email") {
                    if !p.noHp.isEmpty {
                        CopyableValueRow(label: "WhatsApp", value: p.noHp, onCopy: state.copyToClipboard)
                    }
                    if !p.emailUpn.isEmpty {
                        CopyableValueRow(label: "Email UPN", value: p.emailUpn, onCopy: state.copyToClipboard)
                    }
                    ForEach(Array(p.emails.enumerated()), id: \.offset) { idx, e in
                        let lbl = e.label.isEmpty ? "Email \(idx + 1)" : "Email (\(e.label))"
                        CopyableValueRow(label: lbl, value: e.address, onCopy: state.copyToClipboard)
                    }
                }
            }

            if !p.addresses.isEmpty {
                Section("Alamat") {
                    ForEach(Array(p.addresses.enumerated()), id: \.offset) { idx, a in
                        let lbl = a.label.isEmpty ? "Alamat \(idx + 1)" : "Alamat (\(a.label))"
                        CopyableValueRow(label: lbl, value: a.address, onCopy: state.copyToClipboard)
                    }
                }
            }

            if !p.sosialIg.isEmpty || !p.sosialTiktok.isEmpty || !p.sosialLinkedin.isEmpty {
                Section("Sosial Media") {
                    if !p.sosialIg.isEmpty {
                        CopyableValueRow(label: "Instagram", value: p.sosialIg, onCopy: state.copyToClipboard)
                    }
                    if !p.sosialTiktok.isEmpty {
                        CopyableValueRow(label: "TikTok", value: p.sosialTiktok, onCopy: state.copyToClipboard)
                    }
                    if !p.sosialLinkedin.isEmpty {
                        CopyableValueRow(label: "LinkedIn", value: p.sosialLinkedin, onCopy: state.copyToClipboard)
                    }
                }
            }

            if !p.tags.isEmpty || !p.catatan.isEmpty {
                Section("Tags & Catatan") {
                    if !p.tags.isEmpty {
                        CopyableValueRow(label: "Tags", value: p.tags, onCopy: state.copyToClipboard)
                    }
                    if !p.catatan.isEmpty {
                        CopyableValueRow(label: "Catatan", value: p.catatan, onCopy: state.copyToClipboard)
                    }
                }
            }

            let extras = p.extraData
                .filter { !$0.value.isEmpty }
                .sorted { $0.key < $1.key }

            if !extras.isEmpty {
                Section("Kolom Tambahan") {
                    ForEach(extras, id: \.key) { item in
                        CopyableValueRow(
                            label: item.key,
                            value: item.value,
                            onCopy: state.copyToClipboard
                        )
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
