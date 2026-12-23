import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PerPersonFieldEntry: Identifiable {
    let id = UUID()
    var key: String
    var value: String
}

final class PersonFormModel: ObservableObject {
    @Published var draft: CivitasPerson
    @Published var hasBirthDate: Bool
    @Published var birthDate: Date
    @Published var selectedProdiChoice: String
    @Published var selectedFakultasChoice: String
    @Published var perPersonFields: [PerPersonFieldEntry]
    @Published var validationError: String?

    init(person: CivitasPerson?, availableProdi: [String], availableFakultas: [String]) {
        let p = person ?? CivitasPerson()
        self.draft = p

        self.perPersonFields = p.extraData
            .filter { !$0.value.isEmpty }
            .sorted { $0.key < $1.key }
            .map { PerPersonFieldEntry(key: $0.key, value: $0.value) }

        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        if !p.tanggalLahir.isEmpty, let parsed = fmt.date(from: p.tanggalLahir) {
            self.hasBirthDate = true
            self.birthDate = parsed
        } else {
            self.hasBirthDate = false
            self.birthDate = Calendar.current.date(byAdding: .year, value: -20, to: Date()) ?? Date()
        }

        if !p.prodi.isEmpty && availableProdi.contains(p.prodi) {
            self.selectedProdiChoice = p.prodi
        } else if p.prodi.isEmpty && !availableProdi.isEmpty {
            self.selectedProdiChoice = "__custom__"
        } else {
            self.selectedProdiChoice = "__custom__"
        }

        if !p.fakultas.isEmpty && availableFakultas.contains(p.fakultas) {
            self.selectedFakultasChoice = p.fakultas
        } else {
            self.selectedFakultasChoice = "__custom__"
        }
    }
}

public struct PersonFormView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var state: AppState
    @StateObject private var ui: PersonFormModel

    private let isEditing: Bool

    public init(state: AppState, person: CivitasPerson? = nil) {
        self.state = state
        self.isEditing = (person != nil)
        _ui = StateObject(wrappedValue: PersonFormModel(
            person: person,
            availableProdi: state.availableProdi,
            availableFakultas: state.availableFakultas
        ))
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Foto Profil (Opsional)") {
                    HStack(spacing: 14) {
                        AvatarView(
                            nama: ui.draft.nama.isEmpty ? "?" : ui.draft.nama,
                            jenisKelamin: ui.draft.jenisKelamin,
                            photoURL: state.db.photoURL(for: ui.draft.photoPath),
                            size: 54
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Button("Pilih Foto...") {
                                    pickPhoto()
                                }
                                if !ui.draft.photoPath.isEmpty {
                                    Button("Hapus Foto", role: .destructive) {
                                        ui.draft.photoPath = ""
                                    }
                                }
                            }
                            Text("Format PNG, JPG, atau HEIC")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }

                Section("Identitas Utama") {
                    Picker("Peran", selection: $ui.draft.peran) {
                        ForEach(Peran.allCases) { role in
                            Text(role.rawValue).tag(role)
                        }
                    }
                    .pickerStyle(.segmented)

                    if ui.draft.peran == .mahasiswa {
                        TextField("NPM", text: $ui.draft.npm, prompt: Text("Wajib (min. 11 digit)"))
                            .onChange(of: ui.draft.npm) { _, newVal in
                                let digitsOnly = String(newVal.filter { $0.isASCII && $0.isNumber })
                                if digitsOnly != newVal {
                                    ui.draft.npm = digitsOnly
                                }
                                ui.draft.emailUpn = CivitasPerson.generateStudentEmailUPN(from: digitsOnly)
                                ui.draft.angkatan = CivitasPerson.deriveAngkatan(from: digitsOnly)
                            }
                    } else {
                        TextField("NIP", text: $ui.draft.npm, prompt: Text("Opsional"))
                            .onChange(of: ui.draft.npm) { _, newVal in
                                let digitsOnly = String(newVal.filter { $0.isASCII && $0.isNumber })
                                if digitsOnly != newVal {
                                    ui.draft.npm = digitsOnly
                                }
                            }
                    }

                    TextField("Nama Lengkap", text: $ui.draft.nama, prompt: Text("Wajib"))

                    Picker("Jenis Kelamin", selection: $ui.draft.jenisKelamin) {
                        Text("Tidak diisi").tag(JenisKelamin?.none)
                        ForEach(JenisKelamin.allCases) { jk in
                            Text(jk.rawValue).tag(JenisKelamin?.some(jk))
                        }
                    }

                    Toggle("Isi Tanggal Lahir", isOn: $ui.hasBirthDate)
                    if ui.hasBirthDate {
                        DatePicker(
                            "Tanggal Lahir",
                            selection: $ui.birthDate,
                            in: ...Date(),
                            displayedComponents: .date
                        )
                        .datePickerStyle(.graphical)
                    }
                }

                if ui.draft.peran == .mahasiswa {
                    Section("Akademik UPN (Opsional)") {
                        if !state.availableProdi.isEmpty {
                            Picker("Program Studi", selection: $ui.selectedProdiChoice) {
                                Text("Ketik baru / Kosongkan").tag("__custom__")
                                Divider()
                                ForEach(state.availableProdi, id: \.self) { p in
                                    Text(p).tag(p)
                                }
                            }
                            .onChange(of: ui.selectedProdiChoice) { _, newVal in
                                if newVal != "__custom__" {
                                    ui.draft.prodi = newVal
                                }
                            }
                        }
                        if ui.selectedProdiChoice == "__custom__" || state.availableProdi.isEmpty {
                            TextField("Program Studi", text: $ui.draft.prodi, prompt: Text("Contoh: Informatika"))
                        }

                        if !state.availableFakultas.isEmpty {
                            Picker("Fakultas", selection: $ui.selectedFakultasChoice) {
                                Text("Ketik baru / Kosongkan").tag("__custom__")
                                Divider()
                                ForEach(state.availableFakultas, id: \.self) { f in
                                    Text(f).tag(f)
                                }
                            }
                            .onChange(of: ui.selectedFakultasChoice) { _, newVal in
                                if newVal != "__custom__" {
                                    ui.draft.fakultas = newVal
                                }
                            }
                        }
                        if ui.selectedFakultasChoice == "__custom__" || state.availableFakultas.isEmpty {
                            TextField("Fakultas", text: $ui.draft.fakultas, prompt: Text("Contoh: FIK"))
                        }

                        LabeledContent("Angkatan") {
                            let derived = CivitasPerson.deriveAngkatan(from: ui.draft.npm)
                            Text(derived.isEmpty ? "20XX (dari 2 digit awal NPM)" : derived)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Kontak & Email UPN") {
                    TextField("WhatsApp", text: $ui.draft.noHp, prompt: Text("Contoh: 628123456789"))
                        .onChange(of: ui.draft.noHp) { _, newVal in
                            let normalized = CivitasPerson.normalizeWhatsApp(newVal)
                            if normalized != newVal {
                                ui.draft.noHp = normalized
                            }
                        }

                    if ui.draft.peran == .mahasiswa {
                        LabeledContent("Email UPN (Otomatis)") {
                            Text(
                                ui.draft.npm.trimmingCharacters(in: .whitespaces).isEmpty
                                ? "<npm>@student.upnjatim.ac.id"
                                : CivitasPerson.generateStudentEmailUPN(from: ui.draft.npm)
                            )
                            .foregroundStyle(.secondary)
                        }
                    } else {
                        TextField("Email UPN Dosen", text: $ui.draft.emailUpn, prompt: Text(verbatim: "nama@upnjatim.ac.id").foregroundStyle(.secondary))
                    }
                }

                Section {
                    ForEach($ui.draft.emails.indices, id: \.self) { idx in
                        HStack(spacing: 8) {
                            TextField("", text: $ui.draft.emails[idx].label, prompt: Text("Label"))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 145)
                            TextField("", text: $ui.draft.emails[idx].address, prompt: Text(verbatim: "email@domain.com").foregroundStyle(.secondary))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                            Button(role: .destructive) {
                                ui.draft.emails.remove(at: idx)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button {
                        ui.draft.emails.append(EmailEntry(label: "", address: ""))
                    } label: {
                        Label("Tambah Email", systemImage: "plus.circle")
                    }
                } header: {
                    Text("Email Tambahan (Opsional)")
                }

                Section {
                    ForEach($ui.draft.addresses.indices, id: \.self) { idx in
                        HStack(spacing: 8) {
                            TextField("", text: $ui.draft.addresses[idx].label, prompt: Text("Label"))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 145)
                            TextField("", text: $ui.draft.addresses[idx].address, prompt: Text("Alamat lengkap"))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                            Button(role: .destructive) {
                                ui.draft.addresses.remove(at: idx)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button {
                        ui.draft.addresses.append(AddressEntry(label: "", address: ""))
                    } label: {
                        Label("Tambah Alamat", systemImage: "plus.circle")
                    }
                } header: {
                    Text("Alamat (Opsional)")
                }

                Section("Sosial Media (Opsional)") {
                    TextField("Instagram", text: $ui.draft.sosialIg, prompt: Text("@username"))
                    TextField("TikTok", text: $ui.draft.sosialTiktok, prompt: Text("@username"))
                    TextField("LinkedIn", text: $ui.draft.sosialLinkedin, prompt: Text("linkedin.com/in/..."))
                }

                Section("Tags & Catatan Pribadi") {
                    TextField("Tags", text: $ui.draft.tags, prompt: Text("Pisahkan koma, misal: himpunan, satu-kelas"))
                    TextField("Catatan", text: $ui.draft.catatan, prompt: Text("1 catatan pribadi (opsional)"), axis: .vertical)
                        .lineLimit(3...6)
                }

                Section {
                    ForEach($ui.perPersonFields.indices, id: \.self) { idx in
                        HStack(spacing: 8) {
                            TextField("", text: $ui.perPersonFields[idx].key, prompt: Text("Nama Kolom"))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 145)
                            TextField("", text: $ui.perPersonFields[idx].value, prompt: Text("Nilai"))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                            Button(role: .destructive) {
                                ui.perPersonFields.remove(at: idx)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button {
                        ui.perPersonFields.append(PerPersonFieldEntry(key: "", value: ""))
                    } label: {
                        Label("Tambah Kolom", systemImage: "plus.circle")
                    }
                } header: {
                    Text("Kolom Tambahan (Opsional)")
                }

                if let validationError = ui.validationError {
                    Section {
                        Text(validationError)
                            .foregroundStyle(.red)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(isEditing ? "Edit Data" : "Tambah Data Baru")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") { save() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .frame(width: 560, height: 660)
    }

    private func pickPhoto() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let savedName = try state.db.savePhoto(from: url)
            ui.draft.photoPath = savedName
        } catch {
            ui.validationError = "Gagal menyimpan foto: \(error.localizedDescription)"
        }
    }

    private func save() {
        if ui.hasBirthDate {
            let fmt = DateFormatter()
            fmt.dateFormat = "yyyy-MM-dd"
            ui.draft.tanggalLahir = fmt.string(from: ui.birthDate)
        } else {
            ui.draft.tanggalLahir = ""
        }

        if ui.draft.peran == .dosen {
            ui.draft.prodi = ""
            ui.draft.fakultas = ""
            ui.draft.angkatan = ""
        }

        var mergedExtra: [String: String] = [:]
        for entry in ui.perPersonFields {
            let k = entry.key.trimmingCharacters(in: .whitespacesAndNewlines)
            let v = entry.value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !k.isEmpty && !v.isEmpty {
                mergedExtra[k] = v
            }
        }
        ui.draft.extraData = mergedExtra

        do {
            let savedID = try state.db.savePerson(ui.draft)
            state.refreshAll()
            state.selectedPersonIDs = [savedID]
            state.showToast(isEditing ? "✔ Data diperbarui" : "✔ Data ditambahkan")
            dismiss()
        } catch {
            ui.validationError = error.localizedDescription
        }
    }
}
