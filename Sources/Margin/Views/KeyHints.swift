import SwiftUI

/// A small key, drawn only while Command is held.
struct KeyCap: View {
    var text: String
    /// Inside the row's pill the caps sit one step lighter than the pill, so they still read as keys.
    var inPill = false
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .rounded)).monospacedDigit()
            .foregroundStyle(Ink.primary)
            .padding(.horizontal, 4).frame(minWidth: 17, minHeight: 17)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(inPill ? AnyShapeStyle(Ink.primary.opacity(0.1)) : AnyShapeStyle(Ink.cap)).shadow(color: .black.opacity(inPill ? 0 : 0.22), radius: 3, y: 1))
            .fixedSize()
    }
}

/// Key caps for the selected row: ↩ for its main action, then each action that has a key.
struct RowKeys: View {
    var primary: Bool
    var actions: [NavAction]
    var body: some View {
        HStack(spacing: 7) {
            if primary { KeyCap(text: "↩", inPill: true) }
            ForEach(Array(actions.filter { $0.key != nil }.prefix(4).enumerated()), id: \.offset) { _, action in
                HStack(spacing: 3) {
                    KeyCap(text: Self.symbol(action.key!), inPill: true)
                    Text(action.title.split(separator: " ").first.map(String.init) ?? action.title).font(.system(size: 10.5, weight: .medium)).foregroundStyle(Ink.secondary)
                }
            }
        }
        .padding(.horizontal, 5).padding(.vertical, 3)
        .background(Capsule().fill(Ink.cap).shadow(color: .black.opacity(0.22), radius: 4, y: 1))
        .fixedSize()
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    static func symbol(_ key: KeyEquivalent) -> String {
        switch key.character {
        case KeyEquivalent.space.character: "␣"
        case KeyEquivalent.delete.character, KeyEquivalent.deleteForward.character: "⌫"
        case KeyEquivalent.rightArrow.character: "→"
        case KeyEquivalent.leftArrow.character: "←"
        case KeyEquivalent.upArrow.character: "↑"
        case KeyEquivalent.downArrow.character: "↓"
        case KeyEquivalent.return.character: "↩"
        default: String(key.character).uppercased()
        }
    }
}

private struct KeyHint: ViewModifier {
    var keys: String
    var alignment: Alignment
    var active: Bool
    @ObservedObject private var nav = Nav.shared
    func body(content: Content) -> some View {
        content.overlay(alignment: alignment) {
            if active, nav.hints { KeyCap(text: keys).transition(.opacity).allowsHitTesting(false).accessibilityHidden(true) }
        }
        .animation(.easeOut(duration: 0.12), value: nav.hints)
    }
}

extension View {
    /// Shows `keys`, such as "⌘N", while Command is held.
    func keyHint(_ keys: String, alignment: Alignment = .trailing, active: Bool = true) -> some View {
        modifier(KeyHint(keys: keys, alignment: alignment, active: active))
    }
}
