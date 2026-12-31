import MarginCore
import SwiftUI

struct ActivityView: View {
    @ObservedObject var store: ActivityStore
    @AppStorage("activityMode", store: appDefaults) private var mode = "apps"
    @State private var hovered: Spot?
    @ObservedObject private var icons = AppIcons.shared
    @Environment(\.revealed) private var revealed
    struct Spot: Equatable { var day: Int, hour: Int }

    var body: some View {
        let apps = mode == "apps", grid = apps ? store.log.grid(filling: store.screen) : store.agentGrid
        VStack(alignment: .leading, spacing: 6) {
            SectionHeader(section: .activity) {
                HStack(spacing: 10) {
                    tab("Apps", "apps"); tab("Agents", "agents")
                }
                .frame(height: 22).padding(.horizontal, 6).hoverRow().padding(.horizontal, -6)
                .accessibilityElement(children: .contain).accessibilityLabel("Show activity of")
                .navRow("activity:mode", primary: { mode = apps ? "agents" : "apps" }, actions: [
                    NavAction(title: "Apps", key: .leftArrow) { mode = "apps" },
                    NavAction(title: "Agents", key: .rightArrow) { mode = "agents" },
                ])
            }
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top, spacing: 7) {
                    dayLetters
                    VStack(spacing: 4) { heatmap(grid, ceiling: apps ? 3_600 : nil); hourMarks }
                }
                Text(caption(grid, apps: apps)).font(.system(size: 11)).monospacedDigit().foregroundStyle(Ink.tertiary)
                if apps { topApps }
            }.padding(.horizontal, 8).veil("activity", in: .activity)
        }
    }

    private func tab(_ title: String, _ value: String) -> some View {
        Button { mode = value } label: { Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(mode == value ? Ink.primary : Ink.tertiary).contentShape(Rectangle()) }
            .buttonStyle(.plain).accessibilityAddTraits(mode == value ? .isSelected : [])
    }

    /// One row is a day, one square is an hour. Without these marks a square reads as a whole day.
    private var dayLetters: some View {
        VStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { row in
                let day = Calendar.current.date(byAdding: .day, value: row - 6, to: Date())!
                Text(day.formatted(.dateTime.weekday(.narrow))).foregroundStyle(row == (hovered?.day ?? 6) ? Ink.primary : Ink.tertiary).frame(maxHeight: .infinity)
            }
        }
        .font(.system(size: 9, weight: .medium)).frame(width: 9).padding(.bottom, 15).accessibilityHidden(true)
    }

    private var hourMarks: some View {
        HStack(spacing: 0) {
            ForEach([0, 6, 12, 18], id: \.self) { hour in
                Text(String(format: "%02d", hour)).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.system(size: 9, weight: .medium)).monospacedDigit().foregroundStyle(Ink.tertiary).frame(height: 11).accessibilityHidden(true)
    }

    private func heatmap(_ grid: WeekGrid, ceiling: Double?) -> some View {
        GeometryReader { proxy in
            Cells(reveal: revealed ? 1 : 0, grid: grid, ceiling: ceiling, hovered: hovered)
                .animation(revealed ? .easeOut(duration: 0.85).delay(0.18) : .easeIn(duration: 0.1), value: revealed)
                .onContinuousHover { phase in
                    let side = (proxy.size.width + Cells.gap) / 24
                    if case .active(let point) = phase, (0..<7).contains(Int(point.y / side)), (0..<24).contains(Int(point.x / side)) {
                        hovered = Spot(day: Int(point.y / side), hour: Int(point.x / side))
                    } else { hovered = nil }
                }
        }
        .aspectRatio(24.0 / 7.0, contentMode: .fit)
        .accessibilityElement().accessibilityLabel("Last seven days by hour. " + caption(grid, apps: ceiling != nil))
    }

    /// Lights up in a wave from the oldest corner to now.
    private struct Cells: View, Animatable {
        static let gap: CGFloat = 3
        var reveal: Double
        var grid: WeekGrid
        var ceiling: Double?
        var hovered: Spot?
        var animatableData: Double { get { reveal } set { reveal = newValue } }

        var body: some View {
            Canvas { context, size in
                let gap = Self.gap, side = (size.width - gap * 23) / 24
                for day in 0..<7 {
                    for hour in 0..<24 {
                        let level = grid.level(day: day, hour: hour, ceiling: ceiling)
                        let arrival = min(1, max(0, reveal * 1.9 - Double(day + hour) / 29 * 0.9))
                        let path = Path(roundedRect: CGRect(x: CGFloat(hour) * (side + gap), y: CGFloat(day) * (side + gap), width: side, height: side), cornerRadius: 3)
                        context.fill(path, with: .color(Ink.trace(0.055)))
                        if level > 0 { context.fill(path, with: .color(Ink.pink.opacity([0, 0.32, 0.52, 0.76, 1][level] * arrival))) }
                        if hovered == Spot(day: day, hour: hour) { context.fill(path, with: .color(Ink.trace(0.35))) }
                    }
                }
            }
        }
    }

    private func caption(_ grid: WeekGrid, apps: Bool) -> String {
        if let hovered {
            let date = Calendar.current.date(byAdding: .day, value: hovered.day - 6, to: Date())!
            return "\(date.formatted(.dateTime.weekday(.abbreviated))) \(String(format: "%02d:00", hovered.hour))  \(amount(grid.cells[hovered.day][hovered.hour], apps: apps))"
        }
        if grid.isEmpty { return apps ? "Fills in as you work" : "No agent work this week" }
        return "\(amount(grid.total(day: 6), apps: apps)) today"
    }

    private func amount(_ value: Double, apps: Bool) -> String { apps ? Format.duration(value) : "\(Int(value).formatted()) steps" }

    private var topApps: some View {
        let top = store.log.topApps().filter { $0.seconds >= 60 }, most = top.first?.seconds ?? 1
        return VStack(spacing: 6) {
            ForEach(top, id: \.app) { entry in
                let app = icons[entry.app]
                HStack(spacing: 8) {
                    if let icon = app?.icon { Image(decorative: icon, scale: 2).resizable().frame(width: 16, height: 16) } else { Color.clear.frame(width: 16, height: 16) }
                    Text(app?.name ?? entry.app.components(separatedBy: ".").last ?? entry.app).font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1).frame(width: 110, alignment: .leading)
                    GeometryReader { proxy in Capsule().fill(LinearGradient(colors: [Ink.pink.opacity(0.35), Ink.pink], startPoint: .leading, endPoint: .trailing)).frame(width: revealed ? max(3, proxy.size.width * entry.seconds / most) : 0, height: 3).animation(.spring(response: 0.8, dampingFraction: 0.95).delay(revealed ? 0.3 : 0), value: revealed).frame(maxHeight: .infinity) }
                    Text(Format.duration(entry.seconds)).font(.system(size: 11)).monospacedDigit().foregroundStyle(Ink.tertiary).frame(width: 48, alignment: .trailing)
                }.frame(height: 18)
            }
        }
    }
}
