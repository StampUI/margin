#!/usr/bin/env bash
# Compile Resources/AppIcon.icon (open it in Icon Composer) into what the app and the README use.
# Needs Xcode 26. The results are committed, so building Margin does not.
#
#   scripts/make-icon.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
tool="$(dirname "$(xcode-select -p)")/Applications/Icon Composer.app/Contents/Executables/ictool"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT

# Assets.car holds the light, dark, clear and tinted icon for macOS 26.
xcrun actool Resources/AppIcon.icon --compile "$out" --platform macosx --minimum-deployment-target 14.0 \
  --app-icon AppIcon --output-partial-info-plist "$out/partial.plist" --output-format human-readable-text >"$out/log" || { cat "$out/log"; exit 1; }
cp "$out/Assets.car" Resources/
"$tool" Resources/AppIcon.icon --export-image --output-file .github/assets/icon.png --platform macOS --rendition Default --width 512 --height 512 --scale 1 >/dev/null

# The .icns is for macOS 14 and 15. There the shape has to bring its own margin and shadow: 824 of 1024 points.
"$tool" Resources/AppIcon.icon --export-image --output-file "$out/full.png" --platform macOS --rendition Default --width 824 --height 824 --scale 1 >/dev/null
cat >"$out/set.swift" <<'SWIFT'
import AppKit
let folder = CommandLine.arguments[1], icon = NSImage(contentsOfFile: folder + "/full.png")!
try! FileManager.default.createDirectory(atPath: folder + "/AppIcon.iconset", withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] { for scale in [1, 2] {
    let side = base * scale, unit = CGFloat(side) / 1024
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.imageInterpolation = .high
    let shadow = NSShadow()
    shadow.shadowColor = .black.withAlphaComponent(0.3); shadow.shadowBlurRadius = 28 * unit; shadow.shadowOffset = NSSize(width: 0, height: -10 * unit)
    shadow.set()
    icon.draw(in: NSRect(x: 100 * unit, y: 100 * unit, width: 824 * unit, height: 824 * unit))
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(folder)/AppIcon.iconset/icon_\(base)x\(base)\(scale == 2 ? "@2x" : "").png"))
} }
SWIFT
swift "$out/set.swift" "$out"
iconutil -c icns "$out/AppIcon.iconset" -o Resources/AppIcon.icns
echo "Wrote Resources/Assets.car, Resources/AppIcon.icns and .github/assets/icon.png"
