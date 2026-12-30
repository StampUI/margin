#!/usr/bin/env swift
// Draws the Margin app icon with CoreGraphics.
// Writes Resources/AppIcon.icns and .github/assets/icon.png (1024 px).
//
//   swift scripts/make-icon.swift
import AppKit
import CoreGraphics
import CoreImage
import Foundation

let canvas: CGFloat = 1024
let body = CGRect(x: 100, y: 100, width: 824, height: 824)  // macOS icon grid
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func makeContext(_ size: Int) -> CGContext {
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    return ctx
}

/// Rounded square with continuous (superellipse) corners, close to the macOS icon shape.
func squircle(_ r: CGRect, corner c: CGFloat = 0.30, n: CGFloat = 3.6) -> CGPath {
    let p = CGMutablePath()
    let k = r.width * c
    // Corner centers and the quadrant each corner sweeps.
    let corners: [(CGPoint, CGFloat)] = [
        (CGPoint(x: r.maxX - k, y: r.maxY - k), 0),
        (CGPoint(x: r.minX + k, y: r.maxY - k), .pi / 2),
        (CGPoint(x: r.minX + k, y: r.minY + k), .pi),
        (CGPoint(x: r.maxX - k, y: r.minY + k), 3 * .pi / 2),
    ]
    let steps = 90
    for (ci, (center, start)) in corners.enumerated() {
        for i in 0...steps {
            let t = start + CGFloat(i) / CGFloat(steps) * .pi / 2
            let co = cos(t), si = sin(t)
            let x = center.x + k * (co < 0 ? -1 : 1) * pow(abs(co), 2 / n)
            let y = center.y + k * (si < 0 ? -1 : 1) * pow(abs(si), 2 / n)
            (ci == 0 && i == 0) ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
        }
    }
    p.closeSubpath()
    return p
}

func radial(_ ctx: CGContext, center: CGPoint, radius: CGFloat, colors: [CGColor], locs: [CGFloat]) {
    let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locs)!
    ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius,
                           options: [.drawsAfterEndLocation])
}

/// Deterministic film grain as an image.
func grain(_ size: Int, seed: UInt64) -> CGImage {
    var state = seed
    var px = [UInt8](repeating: 0, count: size * size * 4)
    for i in 0..<(size * size) {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        let v = UInt8(truncatingIfNeeded: state >> 56)
        px[i * 4] = v; px[i * 4 + 1] = v; px[i * 4 + 2] = v; px[i * 4 + 3] = 255
    }
    let provider = CGDataProvider(data: Data(px) as CFData)!
    return CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4,
                   space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                   provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
}

// MARK: Atmosphere (the desktop behind the glass)

func atmosphere() -> CGImage {
    let ctx = makeContext(Int(canvas))
    // Base: near black at the top left, deep blue toward the bottom right.
    let base = CGGradient(colorsSpace: space,
                          colors: [rgb(0x05070C), rgb(0x0A1424), rgb(0x16365E)] as CFArray,
                          locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(base, start: CGPoint(x: body.minX, y: body.maxY),
                           end: CGPoint(x: body.maxX, y: body.minY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    // Soft light blooms.
    radial(ctx, center: CGPoint(x: 760, y: 700), radius: 420,
           colors: [rgb(0x4C8FD6, 0.55), rgb(0x4C8FD6, 0)], locs: [0, 1])
    radial(ctx, center: CGPoint(x: 700, y: 260), radius: 520,
           colors: [rgb(0x3F7FC4, 0.75), rgb(0x2A5C99, 0.25), rgb(0x0A1424, 0)], locs: [0, 0.45, 1])
    radial(ctx, center: CGPoint(x: 860, y: 760), radius: 330,
           colors: [rgb(0x7FB2E8, 0.40), rgb(0x7FB2E8, 0)], locs: [0, 1])
    radial(ctx, center: CGPoint(x: 260, y: 840), radius: 420,
           colors: [rgb(0x000000, 0.55), rgb(0x000000, 0)], locs: [0, 1])
    return ctx.makeImage()!
}

func blurred(_ img: CGImage, radius: Double) -> CGImage {
    let ci = CIImage(cgImage: img).clampedToExtent()
    let f = CIFilter(name: "CIGaussianBlur")!
    f.setValue(ci, forKey: kCIInputImageKey)
    f.setValue(radius, forKey: kCIInputRadiusKey)
    let out = f.outputImage!.cropped(to: CGRect(x: 0, y: 0, width: img.width, height: img.height))
    return CIContext(options: [.workingColorSpace: space]).createCGImage(out, from: out.extent)!
}

// MARK: Icon

func renderIcon() -> CGImage {
    let size = Int(canvas)
    let ctx = makeContext(size)
    let shape = squircle(body)
    let full = CGRect(x: 0, y: 0, width: canvas, height: canvas)

    // Drop shadow, as on the macOS icon grid.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: rgb(0x000000, 0.45))
    ctx.addPath(shape); ctx.setFillColor(rgb(0x05070C)); ctx.fillPath()
    ctx.restoreGState()

    let bg = atmosphere()
    ctx.saveGState()
    ctx.addPath(shape); ctx.clip()
    ctx.draw(bg, in: full)

    // A faint menu bar with the clock lit at its right end.
    let barH: CGFloat = 62
    let bar = CGRect(x: body.minX, y: body.maxY - barH, width: body.width, height: barH)
    ctx.setFillColor(rgb(0xFFFFFF, 0.04)); ctx.fill(bar)
    ctx.setFillColor(rgb(0xFFFFFF, 0.12)); ctx.fill(CGRect(x: bar.minX, y: bar.minY, width: bar.width, height: 2))
    let clock = CGRect(x: 698, y: bar.midY - 9, width: 72, height: 18)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 14, color: rgb(0xFFFFFF, 0.6))
    ctx.addPath(CGPath(roundedRect: clock, cornerWidth: 9, cornerHeight: 9, transform: nil))
    ctx.setFillColor(rgb(0xFFFFFF, 0.95)); ctx.fillPath()
    ctx.restoreGState()
    ctx.setFillColor(rgb(0xFFFFFF, 0.30))
    for x in [600.0, 638.0] {
        ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: bar.midY - 9, width: 24, height: 18), cornerWidth: 6, cornerHeight: 6, transform: nil))
    }
    ctx.fillPath()

    // The margin: a tall frosted glass strip on the right.
    let strip = CGRect(x: 612, y: 164, width: 244, height: 664)
    let stripPath = CGPath(roundedRect: strip, cornerWidth: 64, cornerHeight: 64, transform: nil)

    ctx.saveGState()  // strip shadow onto the desktop
    ctx.setShadow(offset: CGSize(width: -8, height: -14), blur: 40, color: rgb(0x000000, 0.55))
    ctx.addPath(stripPath); ctx.setFillColor(rgb(0x0B1626)); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(stripPath); ctx.clip()
    ctx.draw(blurred(bg, radius: 40), in: full)
    // Frost tint, brighter at the top.
    let frost = CGGradient(colorsSpace: space,
                           colors: [rgb(0xDCEBFF, 0.30), rgb(0xBFD6F5, 0.14), rgb(0x9FC0EA, 0.10)] as CFArray,
                           locations: [0, 0.4, 1])!
    ctx.drawLinearGradient(frost, start: CGPoint(x: 0, y: strip.maxY), end: CGPoint(x: 0, y: strip.minY), options: [])
    // Sheen from the top left corner.
    radial(ctx, center: CGPoint(x: strip.minX + 30, y: strip.maxY), radius: 300,
           colors: [rgb(0xFFFFFF, 0.18), rgb(0xFFFFFF, 0)], locs: [0, 1])
    ctx.restoreGState()

    // Hairline edge, lit from the top.
    ctx.saveGState()
    ctx.addPath(stripPath); ctx.setLineWidth(4); ctx.replacePathWithStrokedPath(); ctx.clip()
    let edge = CGGradient(colorsSpace: space,
                          colors: [rgb(0xFFFFFF, 0.85), rgb(0xFFFFFF, 0.28), rgb(0xFFFFFF, 0.10)] as CFArray,
                          locations: [0, 0.35, 1])!
    ctx.drawLinearGradient(edge, start: CGPoint(x: 0, y: strip.maxY), end: CGPoint(x: 0, y: strip.minY), options: [])
    ctx.restoreGState()

    // Contents: one ring (task progress) and short ticks.
    let cx = strip.midX
    let ringC = CGPoint(x: cx, y: strip.maxY - 150)
    let ringR: CGFloat = 62, ringW: CGFloat = 20
    ctx.setLineCap(.round)
    ctx.setLineWidth(ringW)
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.22))
    ctx.addArc(center: ringC, radius: ringR, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
    ctx.strokePath()
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 18, color: rgb(0x5BB98B, 0.6))
    ctx.setStrokeColor(rgb(0x6FD3A0))
    ctx.addArc(center: ringC, radius: ringR, startAngle: .pi / 2, endAngle: .pi / 2 - 1.45 * .pi, clockwise: true)
    ctx.strokePath()
    ctx.restoreGState()

    // Task rows: short horizontal ticks of varying length.
    let left = strip.minX + 50
    ctx.setLineWidth(18)
    let rows: [(CGFloat, CGFloat, CGFloat)] = [(strip.maxY - 300, 144, 0.92), (strip.maxY - 352, 100, 0.55)]
    for (y, w, a) in rows {
        ctx.setStrokeColor(rgb(0xFFFFFF, a))
        ctx.move(to: CGPoint(x: left, y: y)); ctx.addLine(to: CGPoint(x: left + w, y: y)); ctx.strokePath()
    }

    // Quota: a row of thin vertical ticks, part lit.
    let tickCount = 9, tickGap: CGFloat = 16.5
    let tickY0 = strip.minY + 70, tickH: CGFloat = 64
    ctx.setLineWidth(7)
    for i in 0..<tickCount {
        let x = left + 2 + CGFloat(i) * tickGap
        ctx.setStrokeColor(i < 6 ? rgb(0xFFFFFF, 0.88) : rgb(0xFFFFFF, 0.22))
        ctx.move(to: CGPoint(x: x, y: tickY0)); ctx.addLine(to: CGPoint(x: x, y: tickY0 + tickH)); ctx.strokePath()
    }

    // Grain over everything inside the body.
    ctx.saveGState()
    ctx.setBlendMode(.overlay); ctx.setAlpha(0.10)
    ctx.draw(grain(size, seed: 0x4D617267), in: full)
    ctx.restoreGState()

    // Top inner highlight on the body.
    ctx.addPath(shape); ctx.setLineWidth(3); ctx.replacePathWithStrokedPath(); ctx.clip()
    let rim = CGGradient(colorsSpace: space, colors: [rgb(0xFFFFFF, 0.28), rgb(0xFFFFFF, 0)] as CFArray,
                         locations: [0, 0.5])!
    ctx.drawLinearGradient(rim, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.minY), options: [])
    ctx.restoreGState()

    return ctx.makeImage()!
}

func scaled(_ img: CGImage, to px: Int) -> CGImage {
    let ctx = makeContext(px)
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: px, height: px))
    return ctx.makeImage()!
}

func writePNG(_ img: CGImage, to url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: img)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "make-icon", code: 1)
    }
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let icon = renderIcon()
try writePNG(icon, to: root.appendingPathComponent(".github/assets/icon.png"))

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("Margin-\(getpid()).iconset")
try? FileManager.default.removeItem(at: iconset)
for base in [16, 32, 128, 256, 512] {
    try writePNG(scaled(icon, to: base), to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try writePNG(scaled(icon, to: base * 2), to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
let icns = root.appendingPathComponent("Resources/AppIcon.icns")
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
try p.run(); p.waitUntilExit()
try? FileManager.default.removeItem(at: iconset)
guard p.terminationStatus == 0 else { fatalError("iconutil failed") }

if CommandLine.arguments.contains("--preview") {
    try writePNG(scaled(icon, to: 32), to: URL(fileURLWithPath: "/tmp/margin-icon-32.png"))
    try writePNG(scaled(icon, to: 64), to: URL(fileURLWithPath: "/tmp/margin-icon-64.png"))
}
print("Wrote \(icns.path) and .github/assets/icon.png")
