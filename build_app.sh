#!/usr/bin/env zsh
set -euo pipefail

cd "$(dirname "$0")"

echo "Building DatabaseUPN (release, arm64)..."
swift build -c release --build-system native

APP_NAME="${1:-/tmp/Database Civitas UPN.app}"
BIN_PATH=".build/arm64-apple-macosx/release/DatabaseUPN"

rm -rf "$APP_NAME"
mkdir -p "$APP_NAME/Contents/MacOS"
mkdir -p "$APP_NAME/Contents/Resources"

cp "$BIN_PATH" "$APP_NAME/Contents/MacOS/DatabaseUPN"
chmod +x "$APP_NAME/Contents/MacOS/DatabaseUPN"

# Generate native macOS AppIcon.icns using AppKit + SF Symbols
ICON_PNG="/tmp/database_upn_icon_512.png"
swift -e '
import AppKit

let size = CGSize(width: 512, height: 512)
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size.width),
    pixelsHigh: Int(size.height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let rect = CGRect(origin: .zero, size: size).insetBy(dx: 42, dy: 42)
let bgPath = NSBezierPath(roundedRect: rect, xRadius: 95, yRadius: 95)
let gradient = NSGradient(
    starting: NSColor(calibratedRed: 0.12, green: 0.58, blue: 1.0, alpha: 1.0),
    ending: NSColor(calibratedRed: 0.03, green: 0.36, blue: 0.85, alpha: 1.0)
)!
gradient.draw(in: bgPath, angle: -90)

if let symbol = NSImage(systemSymbolName: "person.text.rectangle.fill", accessibilityDescription: nil) {
    let config = NSImage.SymbolConfiguration(pointSize: 215, weight: .regular)
        .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
    if let configured = symbol.withSymbolConfiguration(config) {
        let symSize = configured.size
        let dest = CGRect(
            x: (size.width - symSize.width) / 2,
            y: (size.height - symSize.height) / 2,
            width: symSize.width,
            height: symSize.height
        )
        configured.draw(in: dest)
    }
}

NSGraphicsContext.restoreGraphicsState()
if let png = rep.representation(using: .png, properties: [:]) {
    try png.write(to: URL(fileURLWithPath: "'"$ICON_PNG"'"))
}
'
sips -s format icns "$ICON_PNG" --out "$APP_NAME/Contents/Resources/AppIcon.icns" >/dev/null
rm -f "$ICON_PNG"

cat > "$APP_NAME/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Database Civitas UPN</string>
    <key>CFBundleDisplayName</key>
    <string>Database Civitas UPN</string>
    <key>CFBundleIdentifier</key>
    <string>com.personal.databaseupn</string>
    <key>CFBundleVersion</key>
    <string>1.3.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.3.0</string>
    <key>GitHubRepo</key>
    <string>galuhgarner/database-civitas-upn</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleExecutable</key>
    <string>DatabaseUPN</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP_NAME" >/dev/null 2>&1 || true

echo "Done! Created: $APP_NAME"
