import SwiftUI

public struct StatsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var state: AppState

    private var stats: DatabaseStats? {
        try? state.db.getStats()
    }

    public init(state: AppState) {
        self.state = state
    }

    public var body: some View {
        NavigationStack {
            Form {
                if let stats {
                    Section("Ringkasan") {
                        LabeledContent("Total Data Tersimpan", value: "\(stats.totalOrang)")
                        LabeledContent("Mahasiswa", value: "\(stats.totalMahasiswa)")
                        LabeledContent("Dosen", value: "\(stats.totalDosen)")
                    }

                    Section("Per Program Studi") {
                        ForEach(stats.byProdi, id: \.label) { row in
                            LabeledContent(row.label, value: "\(row.count)")
                        }
                    }

                    Section("Per Angkatan") {
                        ForEach(stats.byAngkatan, id: \.label) { row in
                            LabeledContent(row.label, value: "\(row.count)")
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Statistik Ringkas")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
        .frame(width: 400, height: 480)
    }
}
