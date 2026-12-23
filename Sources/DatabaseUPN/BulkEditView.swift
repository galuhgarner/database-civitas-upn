import SwiftUI

final class BulkEditModel: ObservableObject {
    @Published var selectedIDs: Set<Int64> = []

    @Published var applyJenisKelamin = false
    @Published var jenisKelaminValue: JenisKelamin? = nil

    @Published var applyProdi = false
    @Published var prodiValue = ""

    @Published var applyFakultas = false
    @Published var fakultasValue = ""

    @Published var applyAngkatan = false
    @Published var angkatanValue = ""

    @Published var applyAddTag = false
    @Published var tagValue = ""

    @Published var applyCustomField = false
    @Published var customFieldKey = ""
    @Published var customFieldValue = ""

    @Published var errorMsg: String? = nil
}

public struct BulkEditView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var state: AppState
    @StateObject private var ui = BulkEditModel()
    private let preselectedIDs: Set<Int64>

    public init(state: AppState, preselectedIDs: Set<Int64> = []) {
        self.state = state
        self.preselectedIDs = preselectedIDs
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("\(ui.selectedIDs.count) dari \(state.people.count) data dipilih")
                            .font(.callout.weight(.medium))
                        Spacer()
                        Button("Pilih Semua") {
                            ui.selectedIDs = Set(state.people.map(\.id))
                        }
                        .buttonStyle(.link)
                        Button("Kosongkan") {
                            ui.selectedIDs.removeAll()
                        }
                        .buttonStyle(.link)
                    }

                    List(state.people) { person in
                        Toggle(isOn: Binding(
                            get: { ui.selectedIDs.contains(person.id) },
                            set: { isOn in
                                if isOn {
                                    ui.selectedIDs.insert(person.id)
                                } else {
                                    ui.selectedIDs.remove(person.id)
                                }
                            }
                        )) {
                            HStack {
                                Text(person.nama)
                                Spacer()
                                Text(person.npm.isEmpty ? person.peran.rawValue : person.npm)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(height: 170)
                } header: {
                    Text("1. Pilih Data")
                }

                Section {
                    Toggle("Ubah Jenis Kelamin", isOn: $ui.applyJenisKelamin)
                    if ui.applyJenisKelamin {
                        Picker("Jenis Kelamin", selection: $ui.jenisKelaminValue) {
                            Text("Tidak diisi").tag(JenisKelamin?.none)
                            ForEach(JenisKelamin.allCases) { jk in
                                Text(jk.rawValue).tag(JenisKelamin?.some(jk))
                            }
                        }
                    }

                    Toggle("Ubah Program Studi (Mahasiswa)", isOn: $ui.applyProdi)
                    if ui.applyProdi {
                        TextField("Program Studi", text: $ui.prodiValue, prompt: Text("Contoh: Informatika"))
                    }

                    Toggle("Ubah Fakultas (Mahasiswa)", isOn: $ui.applyFakultas)
                    if ui.applyFakultas {
                        TextField("Fakultas", text: $ui.fakultasValue, prompt: Text("Contoh: FIK"))
                    }

                    Toggle("Ubah Angkatan (Mahasiswa)", isOn: $ui.applyAngkatan)
                    if ui.applyAngkatan {
                        TextField("Angkatan", text: $ui.angkatanValue, prompt: Text("Contoh: 2023"))
                    }

                    Toggle("Tambahkan Tag", isOn: $ui.applyAddTag)
                    if ui.applyAddTag {
                        TextField("Tag", text: $ui.tagValue, prompt: Text("Misal: panitia-pkkmb"))
                    }

                    Toggle("Tambah / Ubah Kolom Tambahan", isOn: $ui.applyCustomField)
                    if ui.applyCustomField {
                        HStack(spacing: 8) {
                            TextField("", text: $ui.customFieldKey, prompt: Text("Nama Kolom"))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 150)
                            TextField("", text: $ui.customFieldValue, prompt: Text("Nilai"))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                } header: {
                    Text("2. Perubahan yang Diterapkan")
                }

                if let errorMsg = ui.errorMsg {
                    Section {
                        Text(errorMsg).foregroundStyle(.red)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Edit Massal (Bulk Edit)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terapkan (\(ui.selectedIDs.count))") { applyBulkEdit() }
                        .buttonStyle(.borderedProminent)
                        .disabled(ui.selectedIDs.isEmpty)
                }
            }
        }
        .frame(width: 540, height: 600)
        .onAppear {
            if !preselectedIDs.isEmpty {
                ui.selectedIDs = preselectedIDs
            } else if ui.selectedIDs.isEmpty {
                ui.selectedIDs = Set(state.people.map(\.id))
            }
        }
    }

    private func applyBulkEdit() {
        ui.errorMsg = nil
        let targets = state.people.filter { ui.selectedIDs.contains($0.id) }
        guard !targets.isEmpty else { return }

        let trimmedTag = ui.tagValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let customKey = ui.customFieldKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let customVal = ui.customFieldValue.trimmingCharacters(in: .whitespacesAndNewlines)

        if ui.applyCustomField && customKey.isEmpty {
            ui.errorMsg = "Nama Kolom Tambahan wajib diisi."
            return
        }

        do {
            for var person in targets {
                if ui.applyJenisKelamin {
                    person.jenisKelamin = ui.jenisKelaminValue
                }

                if person.peran == .mahasiswa {
                    if ui.applyProdi { person.prodi = ui.prodiValue.trimmingCharacters(in: .whitespacesAndNewlines) }
                    if ui.applyFakultas { person.fakultas = ui.fakultasValue.trimmingCharacters(in: .whitespacesAndNewlines) }
                    if ui.applyAngkatan { person.angkatan = ui.angkatanValue.trimmingCharacters(in: .whitespacesAndNewlines) }
                }

                if ui.applyAddTag && !trimmedTag.isEmpty {
                    var existingTags = person.tagList
                    if !existingTags.contains(where: { $0.caseInsensitiveCompare(trimmedTag) == .orderedSame }) {
                        existingTags.append(trimmedTag)
                    }
                    person.tags = existingTags.joined(separator: ", ")
                }

                if ui.applyCustomField && !customKey.isEmpty {
                    if customVal.isEmpty {
                        person.extraData.removeValue(forKey: customKey)
                    } else {
                        person.extraData[customKey] = customVal
                    }
                }

                try state.db.savePerson(person)
            }

            state.refreshAll()
            state.showToast("✔ \(targets.count) data diperbarui")
            dismiss()
        } catch {
            ui.errorMsg = error.localizedDescription
        }
    }
}
