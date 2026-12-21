import SwiftUI

final class CopyRowModel: ObservableObject {
    @Published var justCopied = false
}

public struct CopyableValueRow: View {
    public let label: String
    public let value: String
    public let onCopy: (String, String) -> Void

    @StateObject private var ui = CopyRowModel()

    public init(label: String, value: String, onCopy: @escaping (String, String) -> Void) {
        self.label = label
        self.value = value
        self.onCopy = onCopy
    }

    public var body: some View {
        LabeledContent {
            Button {
                onCopy(value, label)
                withAnimation(.easeInOut(duration: 0.12)) {
                    ui.justCopied = true
                }
                Task {
                    try? await Task.sleep(for: .milliseconds(220))
                    withAnimation(.easeOut(duration: 0.2)) {
                        ui.justCopied = false
                    }
                }
            } label: {
                Text(value)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(.primary)
                    .opacity(ui.justCopied ? 0.3 : 1.0)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Klik untuk menyalin \(label)")
        } label: {
            Text(label)
                .foregroundStyle(.secondary)
        }
    }
}

public struct ToastOverlay: View {
    public let message: String?

    public var body: some View {
        if let message {
            Text(message)
                .font(.callout.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.ultraThickMaterial, in: Capsule())
                .shadow(radius: 6, y: 2)
                .padding(.bottom, 16)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
