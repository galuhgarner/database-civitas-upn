import SwiftUI

public struct FileImportPayload: Identifiable {
    public let id = UUID()
    public let fileName: String
    public let rows: [[String]]
}

final class FileImportMappingModel: ObservableObject {
    @Published var hasHeaderRow: Bool = true
    @Published var updateExisting: Bool = false
    @Published var columnMapping: [Int: ImportFieldTarget] = [:]
    @Published var customColumnNames: [Int: String] = [:]
    @Published var resultMessage: String? = nil
}

public struct FileImportMappingView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var state: AppState
    public let payload: FileImportPayload

    @StateObject private var ui = FileImportMappingModel()

    public init(state: AppState, payload: FileImportPayload) {
        self.state = state
        self.payload = payload
    }

    private var maxColumns: Int {
        payload.rows.map(\.count).max() ?? 0
    }

    private var availableTargets: [(target: ImportFieldTarget, label: String)] {
        ImportFieldTarget.allTargets()
    }

    public var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "doc.text")
                        .foregroundStyle(.secondary)
                    Text(payload.fileName)
                        .font(.headline)
                    Spacer()
                    Text("\(payload.rows.count) baris • \(maxColumns) kolom")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 18) {
                    Toggle("Baris pertama adalah header", isOn: $ui.hasHeaderRow)
                        .onChange(of: ui.hasHeaderRow) { _, _ in refreshGuess() }

                    Toggle("Perbarui jika NPM sama", isOn: $ui.updateExisting)
                }

                Divider()

                Text("Cocokkan kolom dari file ke field aplikasi:")
                    .font(.subheadline.weight(.semibold))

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
                                .frame(width: 180)

                                if ui.columnMapping[colIdx] == .createNew {
                                    TextField("", text: bindingForCustomName(colIdx), prompt: Text("Nama Kolom Baru"))
                                        .labelsHidden()
                                        .textFieldStyle(.roundedBorder)
                                        .frame(width: 180)
                                }

                                Divider()

                                ForEach(0..<min(5, payload.rows.count), id: \.self) { rIdx in
                                    let cell = colIdx < payload.rows[rIdx].count ? payload.rows[rIdx][colIdx] : ""
                                    Text(cell.isEmpty ? "—" : cell)
                                        .font(rIdx == 0 && ui.hasHeaderRow ? .caption.bold() : .caption)
                                        .foregroundStyle(rIdx == 0 && ui.hasHeaderRow ? .primary : .secondary)
                                        .lineLimit(1)
                                        .frame(width: 175, alignment: .leading)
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
                .frame(height: 215)

                if let resultMessage = ui.resultMessage {
                    Text(resultMessage)
                        .font(.callout)
                        .foregroundStyle(.blue)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Pemetaan Kolom Import")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Tutup") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import Data") { runImport() }
                        .buttonStyle(.borderedProminent)
                        .disabled(payload.rows.isEmpty)
                }
            }
        }
        .frame(width: 740, height: 420)
        .onAppear {
            refreshGuess()
        }
    }

    private func bindingForColumn(_ colIdx: Int) -> Binding<ImportFieldTarget> {
        Binding(
            get: { ui.columnMapping[colIdx] ?? .skip },
            set: { newTarget in
                ui.columnMapping[colIdx] = newTarget
                if newTarget == .createNew, (ui.customColumnNames[colIdx] ?? "").isEmpty,
                   ui.hasHeaderRow, let first = payload.rows.first, colIdx < first.count {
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

    private func refreshGuess() {
        if ui.hasHeaderRow, let first = payload.rows.first {
            ui.columnMapping = IOHandler.guessMapping(headers: first)
        } else {
            for idx in 0..<maxColumns where ui.columnMapping[idx] == nil {
                ui.columnMapping[idx] = .skip
            }
        }
    }

    private func runImport() {
        let summary = IOHandler.importRows(
            payload.rows,
            mapping: ui.columnMapping,
            customColumnNames: ui.customColumnNames,
            hasHeaderRow: ui.hasHeaderRow,
            updateExisting: ui.updateExisting,
            into: state.db
        )
        state.refreshAll()
        var msg = "Selesai! Ditambahkan: \(summary.inserted), Diperbarui: \(summary.updated), Dilewati: \(summary.skipped)."
        if !summary.errors.isEmpty {
            msg += "\nError: " + summary.errors.prefix(3).joined(separator: "; ")
        }
        ui.resultMessage = msg
        state.showToast("✔ \(summary.inserted + summary.updated) data diimpor")
    }
}
