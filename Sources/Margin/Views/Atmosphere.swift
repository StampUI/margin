import MarginCore
import SwiftUI

/// Light inside the glass, so the panel has depth over any window, even a black one. It follows the hour.
struct Atmosphere: View {
    var hour: Int
    var strength: Double
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var solid

    private var palette: (high: Color, mid: Color, low: Color) {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        return switch hour {
        case 5..<9: (c(0.98, 0.72, 0.58), c(0.52, 0.58, 0.86), c(0.20, 0.32, 0.58))
        case 9..<17: (c(0.55, 0.80, 0.98), c(0.26, 0.52, 0.84), c(0.12, 0.28, 0.54))
        case 17..<21: (c(0.97, 0.58, 0.48), c(0.52, 0.36, 0.74), c(0.18, 0.18, 0.46))
        default: (c(0.40, 0.58, 0.95), c(0.28, 0.30, 0.72), c(0.08, 0.16, 0.38))
        }
    }

    var body: some View {
        if solid || Display.reducedTransparency {
            // Reduce Transparency: a plain near-black or near-white panel, nothing shows through.
            (scheme == .dark ? Color(red: 0.075, green: 0.075, blue: 0.085) : Color(red: 0.965, green: 0.968, blue: 0.975))
                .allowsHitTesting(false).accessibilityHidden(true)
        } else {
            light
        }
    }

    private var light: some View {
        GeometryReader { proxy in
            let size = proxy.size, colors = palette
            ZStack {
                LinearGradient(colors: [colors.mid.opacity(0.30), colors.low.opacity(0.20), .clear], startPoint: .top, endPoint: .init(x: 0.5, y: 0.75))
                glow(colors.high.opacity(0.42), at: .init(x: 1.02, y: -0.03), radius: size.width * 0.95)
                glow(colors.mid.opacity(0.34), at: .init(x: 0.0, y: 0.20), radius: size.width * 0.85)
                glow(colors.low.opacity(0.65), at: .init(x: 1.0, y: 0.62), radius: size.width * 1.1)
                glow(colors.mid.opacity(0.26), at: .init(x: 0.1, y: 1.03), radius: size.width * 0.95)
            }
            .saturation(scheme == .dark ? 1 : 1.25).opacity(scheme == .dark ? strength : strength * 0.62)
            .overlay { Image(nsImage: Self.grain).resizable(resizingMode: .tile).opacity(scheme == .dark ? 0.055 : 0.045).blendMode(scheme == .dark ? .plusLighter : .multiply) }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func glow(_ color: Color, at center: UnitPoint, radius: CGFloat) -> some View {
        RadialGradient(stops: [.init(color: color, location: 0), .init(color: color.opacity(0.45), location: 0.4), .init(color: color.opacity(0), location: 1)], center: center, startRadius: 0, endRadius: radius)
    }

    /// Film grain. It also hides banding in the wide gradients.
    private static let grain: NSImage = {
        let side = 256
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: side * 4, bitsPerPixel: 32)!
        var seed: UInt64 = 88_172_645_463_325_252
        for index in 0..<side * side {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            let value = UInt8(truncatingIfNeeded: seed >> 24)
            for channel in 0..<3 { rep.bitmapData![index * 4 + channel] = value }
            rep.bitmapData![index * 4 + 3] = 255
        }
        rep.size = NSSize(width: side / 2, height: side / 2)
        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        return image
    }()
}

// MARK: Motion

private struct RevealedKey: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
    /// False while the panel is away. Bars and grids grow in when it turns true.
    var revealed: Bool {
        get { self[RevealedKey.self] }
        set { self[RevealedKey.self] = newValue }
    }
}

/// Comes in from the edge out of focus and settles sharp, one section after another.
private struct Arrive: ViewModifier {
    var index: Int
    @Environment(\.revealed) private var revealed
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content
            .blur(radius: revealed || still ? 0 : 14)
            .offset(x: revealed || still ? 0 : 46)
            .opacity(revealed ? 1 : 0)
            .animation(revealed ? .spring(response: 0.5, dampingFraction: 0.88).delay(0.03 + Double(index) * 0.04) : .easeIn(duration: 0.16), value: revealed)
    }
}

extension View { func arrive(_ index: Int) -> some View { modifier(Arrive(index: index)) } }
