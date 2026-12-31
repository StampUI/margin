import MarginCore
import SwiftUI

enum Ink {
    static let primary = pair((0.05, 0.07, 0.12, 0.94), (1, 1, 1, 0.95))
    // With Increase Contrast on, quiet text still reaches 4.5:1 on the glass.
    static let secondary = pair((0.05, 0.07, 0.12, 0.72), (1, 1, 1, 0.68), high: ((0.02, 0.03, 0.06, 0.88), (1, 1, 1, 0.86)))
    static let tertiary = pair((0.05, 0.07, 0.12, 0.57), (1, 1, 1, 0.48), high: ((0.02, 0.03, 0.06, 0.78), (1, 1, 1, 0.74)))
    static let faint = trace(0.1)
    /// Text on a button filled with `primary`.
    static let inverse = pair((1, 1, 1, 1), (0, 0, 0, 0.88))
    /// The brightest point of a light that passes over text.
    static let shine = pair((0.05, 0.07, 0.12, 1), (1, 1, 1, 1))
    /// A key cap that shows while Command is held. Solid, as it sits on top of text.
    static let cap = pair((1, 1, 1, 1), (0.19, 0.19, 0.21, 1))

    static let pink = pair((0.88, 0.20, 0.52, 1), (0.94, 0.31, 0.61, 1))
    static let orange = pair((0.78, 0.33, 0.17, 1), (0.92, 0.53, 0.40, 1))
    static let green = pair((0.13, 0.60, 0.40, 1), (0.42, 0.80, 0.60, 1))
    static let violet = pair((0.42, 0.36, 0.86, 1), (0.66, 0.61, 0.97, 1))

    /// A raised piece of glass. Light glass needs far more white than dark glass to look raised.
    static func surface(_ level: Double) -> Color { pair((1, 1, 1, min(0.85, level * 6.5)), (1, 1, 1, level)) }
    /// An empty cell, an unlit tick, a rim.
    static func trace(_ level: Double) -> Color { pair((0.05, 0.10, 0.22, level * 0.95), (1, 1, 1, level)) }

    private typealias RGBA = (Double, Double, Double, Double)
    private static func pair(_ light: RGBA, _ dark: RGBA, high: (RGBA, RGBA)? = nil) -> Color {
        func color(_ c: RGBA) -> NSColor { NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: c.3) }
        let light = color(light), dark = color(dark)
        guard let high else { return Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light }) }
        let strongLight = color(high.0), strongDark = color(high.1)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let strong = Display.increasedContrast(appearance)
            return appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? (strong ? strongDark : dark) : (strong ? strongLight : light)
        })
    }

    static func of(_ provider: Provider) -> Color {
        switch provider {
        case .claude: orange
        case .codex: green
        case .antigravity: violet
        }
    }
}

/// Depth comes from a lighter fill, never from an outline.
struct GlassFill: ViewModifier {
    var radius: CGFloat
    var fill: Double
    func body(content: Content) -> some View {
        content.background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Ink.surface(fill)))
    }
}

/// The system's display settings that change how the panel is drawn.
enum Display {
    static func increasedContrast(_ appearance: NSAppearance? = nil) -> Bool {
        if NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast { return true }
        let name = appearance?.name
        return name == .accessibilityHighContrastAqua || name == .accessibilityHighContrastDarkAqua
            || name == .accessibilityHighContrastVibrantDark || name == .accessibilityHighContrastVibrantLight
    }
    static var reducedTransparency: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency }
}

/// Invisible until hovered or selected with the keyboard, then a faint glass row.
struct HoverRow: ViewModifier {
    var active = false
    @State private var hovering = false
    @Environment(\.navSelected) private var selected
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous), lit = hovering || selected
        content
            .background(shape.fill(Ink.surface(lit ? 0.065 : active ? 0.04 : 0)))
            .contentShape(shape)
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: lit)
    }
}

extension View {
    func glass(_ radius: CGFloat, fill: Double = 0.06) -> some View { modifier(GlassFill(radius: radius, fill: fill)) }
    func hoverRow(active: Bool = false) -> some View { modifier(HoverRow(active: active)) }
}

struct SectionHeader<Trailing: View>: View {
    var section: PanelSection
    var title: String?
    var count: Int?
    @ViewBuilder var trailing: Trailing
    @State private var hovering = false
    @ObservedObject private var nav = Nav.shared

    var body: some View {
        HStack(spacing: 6) {
            Text(title ?? section.title).font(.system(size: 11.5, weight: .medium))
            if let count, count > 0 {
                Text("\(count)").font(.system(size: 11.5, weight: .medium)).monospacedDigit().foregroundStyle(Ink.tertiary).contentTransition(.numericText())
            }
            Spacer()
            SectionEye(section: section, hovering: hovering || nav.selected != nil && nav.selectedSection == section.rawValue)
            trailing
        }
        .foregroundStyle(Ink.secondary)
        .padding(.horizontal, 8)
        .frame(height: 26).contentShape(Rectangle()).onHover { hovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isHeader)
    }
}

struct ChipLabel: View {
    var symbol: String?
    var text: String
    var color: Color = Ink.secondary
    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).font(.system(size: 9.5, weight: .medium)) }
            Text(text).font(.system(size: 11, weight: .medium)).lineLimit(1).truncationMode(.middle)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8).frame(height: 22)
        .glass(11, fill: 0.075)
        .contentShape(Capsule())
    }
}

struct IconButton: View {
    var symbol: String
    var label: String
    var size: CGFloat = 11
    var color: Color = Ink.tertiary
    var action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size, weight: .medium))
                .foregroundStyle(hovering ? Ink.primary : color)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Ink.surface(hovering ? 0.1 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain).onHover { hovering = $0 }.help(label).accessibilityLabel(label)
    }
}

/// A checkbox whose rim fills as steps are finished.
struct ProgressRing: View {
    var progress: Double
    var done = false
    var hovering = false
    var size: CGFloat = 15
    var body: some View {
        ZStack {
            Circle().strokeBorder(Ink.trace(hovering ? 0.6 : 0.3), lineWidth: 1.4)
            Circle().inset(by: 0.7).trim(from: 0, to: progress).stroke(Ink.green, style: .init(lineWidth: 1.6, lineCap: .round)).rotationEffect(.degrees(-90))
            if done { Circle().fill(Ink.green) }
            if done || hovering {
                Image(systemName: "checkmark").font(.system(size: size * 0.5, weight: .bold)).foregroundStyle(done ? Ink.inverse : Ink.secondary)
            }
        }
        .frame(width: size, height: size)
    }
}

struct RingButton: View {
    var progress: Double = 0
    var done = false
    var size: CGFloat = 15
    var label: String
    var action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            ProgressRing(progress: progress, done: done, hovering: hovering, size: size).frame(width: 22, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hovering = $0 }.accessibilityLabel(label).accessibilityAddTraits(done ? .isSelected : [])
    }
}

/// Real icons of the apps on this Mac, so no logos ship with Margin.
/// The first load of an icon can take over 100 ms, so it always happens off the main thread.
@MainActor
final class AppIcons: ObservableObject {
    static let shared = AppIcons()
    struct Entry { var icon: CGImage, name: String }
    @Published private var entries: [String: Entry] = [:]
    private var asked = Set<String>()

    subscript(bundleID: String) -> Entry? {
        if let entry = entries[bundleID] { return entry }
        if asked.insert(bundleID).inserted {
            Task {
                if let entry = await Task.detached(priority: .userInitiated, operation: { Self.load(bundleID) }).value { entries[bundleID] = entry }
            }
        }
        return nil
    }

    static func id(_ provider: Provider) -> String {
        let ids = switch provider {
        case .claude: ["com.anthropic.claudefordesktop"]
        case .codex: ["com.openai.codex", "com.openai.chat"]
        case .antigravity: ["com.google.antigravity"]
        }
        return ids.first { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil } ?? ids[0]
    }
    static let providers = Dictionary(uniqueKeysWithValues: Provider.allCases.map { ($0, id($0)) })

    func warm(_ bundleIDs: [String]) { for id in bundleIDs + Self.providers.values { _ = self[id] } }

    nonisolated private static func load(_ bundleID: String) -> Entry? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        var rect = CGRect(x: 0, y: 0, width: 48, height: 48)
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        guard let context = CGContext(data: nil, width: 48, height: 48, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let source = icon.cgImage(forProposedRect: &rect, context: NSGraphicsContext(cgContext: context, flipped: false), hints: nil) else { return nil }
        context.interpolationQuality = .high
        context.draw(source, in: CGRect(x: 0, y: 0, width: 48, height: 48))
        return context.makeImage().map { Entry(icon: $0, name: name) }
    }
}

struct ProviderIcon: View {
    var provider: Provider
    var size: CGFloat = 20
    @ObservedObject private var icons = AppIcons.shared
    var body: some View {
        if let icon = icons[AppIcons.providers[provider] ?? ""]?.icon {
            Image(decorative: icon, scale: 2).resizable().interpolation(.high).frame(width: size, height: size)
        } else {
            Image(systemName: "sparkle").font(.system(size: size * 0.55, weight: .semibold)).foregroundStyle(Ink.of(provider)).frame(width: size, height: size)
        }
    }
}
