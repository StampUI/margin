import SwiftUI

/// How much is left, in thin ticks that fill in when the panel arrives.
struct TickBar: View {
    var value: Double
    var color: Color
    @Environment(\.revealed) private var revealed
    var body: some View {
        Ticks(value: revealed ? value : 0, color: color).animation(.spring(response: 0.9, dampingFraction: 0.95).delay(revealed ? 0.16 : 0), value: revealed)
            .animation(.spring(response: 0.6, dampingFraction: 0.95), value: value).accessibilityHidden(true)
    }

    private struct Ticks: View, Animatable {
        var value: Double
        var color: Color
        var animatableData: Double { get { value } set { value = newValue } }
        var body: some View {
            Canvas { context, size in
                let count = 28, gap: CGFloat = 1.75, width = (size.width - gap * CGFloat(count - 1)) / CGFloat(count)
                let lit = value <= 0.001 ? 0 : max(1, Int((value * Double(count)).rounded()))
                let light = GraphicsContext.Shading.linearGradient(Gradient(colors: [color, color.opacity(0.62)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height))
                for index in 0..<count {
                    let path = Path(roundedRect: CGRect(x: CGFloat(index) * (width + gap), y: 0, width: width, height: size.height), cornerRadius: width / 2)
                    context.fill(path, with: index < lit ? light : .color(Ink.trace(0.09)))
                }
            }
        }
    }
}
