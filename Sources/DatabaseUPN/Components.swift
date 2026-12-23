import AppKit
import SwiftUI

public struct AvatarView: View {
    public let nama: String
    public let jenisKelamin: JenisKelamin?
    public let photoURL: URL?
    public let size: CGFloat
    public let isSelected: Bool

    public init(
        nama: String,
        jenisKelamin: JenisKelamin?,
        photoURL: URL?,
        size: CGFloat = 32,
        isSelected: Bool = false
    ) {
        self.nama = nama
        self.jenisKelamin = jenisKelamin
        self.photoURL = photoURL
        self.size = size
        self.isSelected = isSelected
    }

    private var fallbackColor: Color {
        switch jenisKelamin {
        case .perempuan: return .pink
        case .lakiLaki: return .blue
        case nil: return .gray
        }
    }

    public var body: some View {
        Group {
            if let photoURL, let nsImage = NSImage(contentsOf: photoURL) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(isSelected ? Color.white.opacity(0.25) : fallbackColor.opacity(0.20))
                    .frame(width: size, height: size)
                    .overlay {
                        Text(String(nama.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased())
                            .font(.system(size: size * 0.44, weight: .bold))
                            .foregroundStyle(isSelected ? Color.white : fallbackColor)
                    }
            }
        }
    }
}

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
