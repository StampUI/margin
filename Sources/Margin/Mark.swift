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
