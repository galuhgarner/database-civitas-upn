import SwiftUI

final class PasteImportModel: ObservableObject {
    @Published var rawText: String = ""
    @Published var delimiter: TextDelimiter = .auto
    @Published var hasHeaderRow: Bool = true
    @Published var updateExisting: Bool = false
    @Published var parsedRows: [[String]] = []
    @Published var columnMapping: [Int: ImportFieldTarget] = [:]
    @Published var customColumnNames: [Int: String] = [:]
    @Published var resultMessage: String?
}

public struct PasteImportView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var state: AppState
    @StateObject private var ui = PasteImportModel()

    public init(state: AppState) {
        self.state = state
    }

    private var maxColumns: Int {
        ui.parsedRows.map(\.count).max() ?? 0
    }

    private var availableTargets: [(target: ImportFieldTarget, label: String)] {
        ImportFieldTarget.allTargets()
    }

    public var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Picker("Pemisah:", selection: $ui.delimiter) {
                        ForEach(TextDelimiter.allCases) { d in
                            Text(d.rawValue).tag(d)
                        }
                    }
                    .frame(width: 220)
                    .onChange(of: ui.delimiter) { _, _ in reparse() }

                    Toggle("Baris pertama adalah header", isOn: $ui.hasHeaderRow)
                        .onChange(of: ui.hasHeaderRow) { _, _ in reparse() }

                    Toggle("Perbarui jika NPM sama", isOn: $ui.updateExisting)
                }

                Text("Tempel teks dari Excel (Tab) atau CSV (Koma) di bawah ini:")
                    .font(.headline)

                TextEditor(text: $ui.rawText)
                    .font(.system(.body, design: .monospaced))
                    .frame(height: 130)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.secondary.opacity(0.3))
                    )
                    .onChange(of: ui.rawText) { _, _ in reparse() }

                if maxColumns > 0 {
                    Text("Pemetaan Kolom (\(ui.parsedRows.count) baris terdeteksi):")
                        .font(.headline)

                    ScrollView(.horizontal) {
                        HStack(alignment: .top, spacing: 10) {
                            ForEach(0..<maxColumns, id: \.self) { colIdx in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Kolom \(colIdx + 1)")
                                        .font(.caption.bold())
                                        .foregroundStyle(.secondary)

                                    Picker("", selection: bindingForColumn(colIdx)) {
                                        ForEach(availableTargets, id: \.target) { item in
                                            Text(item.label).tag(item.target)
                                        }
                                    }
                                    .labelsHidden()
                                    .frame(width: 175)

                                    if ui.columnMapping[colIdx] == .createNew {
                                        TextField("", text: bindingForCustomName(colIdx), prompt: Text("Nama Kolom Baru"))
                                            .labelsHidden()
                                            .textFieldStyle(.roundedBorder)
                                            .frame(width: 175)
                                    }

                                    Divider()

                                    ForEach(0..<min(4, ui.parsedRows.count), id: \.self) { rIdx in
                                        let cell = colIdx < ui.parsedRows[rIdx].count ? ui.parsedRows[rIdx][colIdx] : ""
                                        Text(cell.isEmpty ? "—" : cell)
                                            .font(rIdx == 0 && ui.hasHeaderRow ? .caption.bold() : .caption)
                                            .foregroundStyle(rIdx == 0 && ui.hasHeaderRow ? .primary : .secondary)
                                            .lineLimit(1)
                                            .frame(width: 170, alignment: .leading)
                                    }
                                }
                                .padding(8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.secondary.opacity(0.08))
                                )
                            }
                        }
                    }
                    .frame(height: 155)
                }

                if let resultMessage = ui.resultMessage {
                    Text(resultMessage)
                        .font(.callout)
                        .foregroundStyle(.blue)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Tambah / Import dari Teks")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Tutup") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import Data") { runImport() }
                        .buttonStyle(.borderedProminent)
                        .disabled(ui.parsedRows.isEmpty)
                }
            }
        }
        .frame(width: 720, height: 540)
    }

    private func bindingForColumn(_ colIdx: Int) -> Binding<ImportFieldTarget> {
        Binding(
            get: { ui.columnMapping[colIdx] ?? .skip },
            set: { newTarget in
                ui.columnMapping[colIdx] = newTarget
                if newTarget == .createNew, (ui.customColumnNames[colIdx] ?? "").isEmpty,
                   ui.hasHeaderRow, let first = ui.parsedRows.first, colIdx < first.count {
                    ui.customColumnNames[colIdx] = first[colIdx]
                }
            }
        )
    }

    private func bindingForCustomName(_ colIdx: Int) -> Binding<String> {
        Binding(
            get: { ui.customColumnNames[colIdx] ?? "" },
            set: { ui.customColumnNames[colIdx] = $0 }
        )
    }

    private func reparse() {
        ui.parsedRows = IOHandler.parseDelimitedText(ui.rawText, delimiter: ui.delimiter)
        guard let first = ui.parsedRows.first else {
            ui.columnMapping = [:]
            return
        }
        if ui.hasHeaderRow {
            ui.columnMapping = IOHandler.guessMapping(headers: first)
        } else {
            for idx in 0..<maxColumns where ui.columnMapping[idx] == nil {
                ui.columnMapping[idx] = .skip
            }
        }
    }

    private func runImport() {
        let summary = IOHandler.importRows(
            ui.parsedRows,
            mapping: ui.columnMapping,
            customColumnNames: ui.customColumnNames,
            hasHeaderRow: ui.hasHeaderRow,
            updateExisting: ui.updateExisting,
            into: state.db
        )
        state.refreshAll()
        var msg = "Selesai! Ditambahkan: \(summary.inserted), Diperbarui: \(summary.updated), Dilewati: \(summary.skipped)."
        if !summary.errors.isEmpty {
            msg += "\nCatatan error: " + summary.errors.prefix(3).joined(separator: "; ")
        }
        ui.resultMessage = msg
        state.showToast("✔ \(summary.inserted + summary.updated) data diimpor")
    }
}
