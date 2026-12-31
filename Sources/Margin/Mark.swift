import AppKit

/// The Margin mark: a day with a margin cut from its right side.
enum Mark {
    /// Black and white follow the menu bar on their own. The slice is thinner glass. Lit, it is orange and the disc takes the bar's text colour.
    /// `meeting` draws a hairline ring that grows clockwise from twelve o'clock in the quarter hour before a meeting: 0 to 1, and 1 is the closed ring, in green.
    /// `fade` dims the ring as it goes away. Lit wins over the ring. Only colour makes the image a non-template one.
    static func menuBar(lit: Bool, meeting: Double? = nil, fade: Double = 1) -> NSImage {
        let ring = lit ? nil : meeting.map { min(1, max(0, $0)) }
        let closed = ring.map { $0 >= 1 } ?? false
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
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
            if let ring, ring > 0 {
                let arc = NSBezierPath()
                arc.lineWidth = 1
                arc.lineCapStyle = .round
                if closed { arc.appendOval(in: NSRect(x: center.x - 8.1, y: center.y - 8.1, width: 16.2, height: 16.2)) }
                else { arc.appendArc(withCenter: center, radius: 8.1, startAngle: 90, endAngle: 90 - 360 * ring, clockwise: true) }
                (closed ? NSColor.systemGreen : .labelColor).withAlphaComponent(fade).setStroke()
                arc.stroke()
            }
            return true
        }
        image.isTemplate = !lit && !closed
        return image
    }

    /// "Design review in 6 min", or "Meeting in 6 min" when privacy hides the title. "Design review now" once it starts.
    static func meetingLabel(_ title: String?, start: Date, now: Date = Date()) -> String {
        let name = title.flatMap { $0.isEmpty ? nil : $0 } ?? "Meeting"
        let wait = start.timeIntervalSince(now)
        return wait <= 0 ? "\(name) now" : "\(name) in \(max(1, Int((wait / 60).rounded(.up)))) min"
    }
}

/// The menu bar mark at 8x: plain, the meeting ring at 0, half and closed, and lit (which hides the ring), on a dark and a light strip. `MARGIN_VIEW=mark` writes it.
enum MarkSnapshot {
    static func write(to path: String) {
        let scale: CGFloat = 8, cell: CGFloat = 18 * scale, pad: CGFloat = 4 * scale
        let states: [(lit: Bool, meeting: Double?)] = [(false, nil), (false, 0), (false, 0.5), (false, 1), (true, 0.5)]
        let size = NSSize(width: pad + CGFloat(states.count) * (cell + pad), height: 2 * (cell + 2 * pad))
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
                for (column, state) in states.enumerated() {
                    let image = Mark.menuBar(lit: state.lit, meeting: state.meeting)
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
