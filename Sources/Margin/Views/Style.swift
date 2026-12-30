import MarginCore
import SwiftUI

enum Ink {
    static let primary = Color.white.opacity(0.95)
    static let secondary = Color.white.opacity(0.66)
    static let tertiary = Color.white.opacity(0.46)
    static let faint = Color.white.opacity(0.1)

    static let pink = Color(red: 0.94, green: 0.31, blue: 0.61)
    static let orange = Color(red: 0.92, green: 0.53, blue: 0.40)
    static let green = Color(red: 0.42, green: 0.80, blue: 0.60)
    static let violet = Color(red: 0.66, green: 0.61, blue: 0.97)

    static func of(_ provider: Provider) -> Color {
        switch provider {
        case .claude: orange
        case .codex: green
        case .antigravity: violet
        }
    }
}

/// A one-point edge that catches light from above, like the rim of a sheet of glass.
struct GlassEdge: ViewModifier {
    var radius: CGFloat
    var strength: Double = 1
    var fill: Double = 0.06
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(shape.fill(Color.white.opacity(fill)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.26 * strength), .white.opacity(0.06 * strength)], startPoint: .top, endPoint: .bottom), lineWidth: 1).allowsHitTesting(false))
    }
}

/// Invisible until hovered, then a faint glass row.
struct HoverRow: ViewModifier {
    var active = false
    @State private var hovering = false
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        content
            .background(shape.fill(Color.white.opacity(hovering ? 0.065 : active ? 0.04 : 0)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.2), .white.opacity(0.03)], startPoint: .topLeading, endPoint: .bottomTrailing)).opacity(hovering ? 1 : 0).allowsHitTesting(false))
            .contentShape(shape)
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

extension View {
    func glass(_ radius: CGFloat, strength: Double = 1, fill: Double = 0.06) -> some View { modifier(GlassEdge(radius: radius, strength: strength, fill: fill)) }
    func hoverRow(active: Bool = false) -> some View { modifier(HoverRow(active: active)) }
}

struct SectionHeader<Trailing: View>: View {
    var section: PanelSection
    var title: String?
    var count: Int?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: section.symbol).font(.system(size: 10.5, weight: .medium)).frame(width: 14)
            Text(title ?? section.title).font(.system(size: 12, weight: .medium))
            if let count, count > 0 {
                Text("\(count)").font(.system(size: 9.5, weight: .bold)).monospacedDigit()
                    .foregroundStyle(.black.opacity(0.85)).padding(.horizontal, 4.5).frame(minWidth: 15, minHeight: 15)
                    .background(Capsule().fill(Color.white.opacity(0.78)))
            }
            Spacer()
            trailing
        }
        .foregroundStyle(Ink.secondary)
        .padding(.horizontal, 8)
        .frame(height: 24)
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
        .glass(11, strength: 0.6)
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
                .background(Circle().fill(Color.white.opacity(hovering ? 0.1 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain).onHover { hovering = $0 }.help(label).accessibilityLabel(label)
    }
}

/// How much is left, in thin ticks.
struct TickBar: View {
    var value: Double
    var color: Color
    var count = 28
    var body: some View {
        Canvas { context, size in
            let gap: CGFloat = 1.5, width = (size.width - gap * CGFloat(count - 1)) / CGFloat(count)
            let lit = value <= 0 ? 0 : max(1, Int((value * Double(count)).rounded()))
            for index in 0..<count {
                let rect = CGRect(x: CGFloat(index) * (width + gap), y: 0, width: width, height: size.height)
                context.fill(Path(roundedRect: rect, cornerRadius: 0.8), with: .color(index < lit ? color : .white.opacity(0.11)))
            }
        }
        .accessibilityHidden(true)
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
            Circle().strokeBorder(Color.white.opacity(hovering ? 0.6 : 0.3), lineWidth: 1.4)
            Circle().inset(by: 0.7).trim(from: 0, to: progress).stroke(Ink.green, style: .init(lineWidth: 1.6, lineCap: .round)).rotationEffect(.degrees(-90))
            if done { Circle().fill(Ink.green) }
            if done || hovering {
                Image(systemName: "checkmark").font(.system(size: size * 0.5, weight: .bold)).foregroundStyle(done ? .black.opacity(0.8) : Ink.secondary)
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
@MainActor
enum AppIcon {
    private static var cache: [String: (icon: NSImage, name: String)] = [:]

    static func app(_ bundleID: String) -> (icon: NSImage, name: String)? {
        if let hit = cache[bundleID] { return hit }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        let entry = (NSWorkspace.shared.icon(forFile: url.path), name)
        cache[bundleID] = entry
        return entry
    }

    static func provider(_ provider: Provider) -> NSImage? {
        let ids = switch provider {
        case .claude: ["com.anthropic.claudefordesktop"]
        case .codex: ["com.openai.codex", "com.openai.chat"]
        case .antigravity: ["com.google.antigravity"]
        }
        return ids.lazy.compactMap { app($0)?.icon }.first
    }
}

struct ProviderIcon: View {
    var provider: Provider
    var size: CGFloat = 20
    var body: some View {
        if let icon = AppIcon.provider(provider) {
            Image(nsImage: icon).resizable().interpolation(.high).frame(width: size, height: size)
        } else {
            Image(systemName: "sparkle").font(.system(size: size * 0.55, weight: .semibold)).foregroundStyle(Ink.of(provider)).frame(width: size, height: size)
        }
    }
}
