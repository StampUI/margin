import AppKit

/// The Margin mark: a day with a margin cut from its right side.
enum Mark {
    /// Black and white follow the menu bar on their own. The slice is thinner glass. Lit, it is orange and the disc takes the bar's text colour.
    static func menuBar(lit: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY), radius: CGFloat = 6.6, cut: CGFloat = 2, gap: CGFloat = 1.7
            let angle = acos(cut / radius) * 180 / .pi
            let day = NSBezierPath()
            day.appendArc(withCenter: NSPoint(x: center.x - gap / 2, y: center.y), radius: radius, startAngle: angle, endAngle: 360 - angle)
            day.close()
            let slice = NSBezierPath()
            slice.appendArc(withCenter: NSPoint(x: center.x + gap / 2, y: center.y), radius: radius, startAngle: -angle, endAngle: angle)
            slice.close()
            NSColor.labelColor.setFill(); day.fill()
            (lit ? NSColor.systemOrange : .labelColor.withAlphaComponent(0.5)).setFill(); slice.fill()
            return true
        }
        image.isTemplate = !lit
        return image
    }
}

/// The menu bar mark at 8x, plain and lit, on a dark and a light strip. `MARGIN_VIEW=mark` writes it.
enum MarkSnapshot {
    static func write(to path: String) {
        let scale: CGFloat = 8, cell: CGFloat = 16 * scale, pad: CGFloat = 4 * scale
        let size = NSSize(width: pad + 2 * (cell + pad), height: 2 * (cell + 2 * pad))
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        for (row, dark) in [(0, true), (1, false)] {
            let strip = NSRect(x: 0, y: CGFloat(1 - row) * (cell + 2 * pad), width: size.width, height: cell + 2 * pad)
            (dark ? NSColor(white: 0.1, alpha: 1) : NSColor(white: 0.93, alpha: 1)).setFill()
            strip.fill()
            // Template images take the menu bar's text colour, so draw them under the strip's own appearance.
            NSAppearance(named: dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance {
                for (column, lit) in [(0, false), (1, true)] {
                    let image = Mark.menuBar(lit: lit)
                    let rect = NSRect(x: pad + CGFloat(column) * (cell + pad), y: strip.minY + pad, width: cell, height: cell)
                    if image.isTemplate {
                        // Template images draw black; tint them like the menu bar does.
                        let tinted = NSImage(size: image.size, flipped: false) { bounds in
                            image.draw(in: bounds)
                            (dark ? NSColor.white : NSColor.black).set()
                            bounds.fill(using: .sourceAtop)
                            return true
                        }
                        tinted.draw(in: rect)
                    } else { image.draw(in: rect) }
                }
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
