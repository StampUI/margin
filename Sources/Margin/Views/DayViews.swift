import MarginCore
import SwiftUI

struct TodayView: View {
    @ObservedObject var store: CalendarStore

    var body: some View {
        TimelineView(.everyMinute) { _ in
            VStack(alignment: .leading, spacing: 1) {
                SectionHeader(section: .today, title: store.showsTomorrow && !store.events.isEmpty ? "Tomorrow" : nil) { EmptyView() }
                if store.needsAccess {
                    Button { store.requestAccess() } label: {
                        HStack { Text("Connect Calendar").font(.system(size: 13)); Spacer(); Image(systemName: "arrow.right").font(.system(size: 10, weight: .medium)) }
                            .foregroundStyle(Ink.secondary).padding(.horizontal, 8).frame(height: 32).hoverRow()
                    }.buttonStyle(.plain)
                } else {
                    ForEach(store.reminders.prefix(3)) { ReminderRow(item: $0, store: store) }
                    ForEach(store.events.prefix(4)) { EventRow(item: $0, store: store, tomorrow: store.showsTomorrow) }
                    if store.events.isEmpty, store.reminders.isEmpty {
                        Text("Nothing scheduled").font(.system(size: 12.5)).foregroundStyle(Ink.tertiary).padding(.horizontal, 8).frame(height: 28)
                    }
                }
            }
        }
    }
}

private struct EventRow: View {
    var item: AgendaItem
    var store: CalendarStore
    var tomorrow: Bool
    @State private var hovering = false

    var body: some View {
        let wait = item.start.timeIntervalSinceNow, live = !item.allDay && wait <= 0, soon = !item.allDay && wait < 900
        HStack(spacing: 6) {
            Capsule().fill(Color(nsColor: item.color)).frame(width: 3, height: 16).frame(width: 22)
            Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            Spacer(minLength: 6)
            if let link = item.link, !tomorrow, soon || hovering {
                Button { NSWorkspace.shared.open(link) } label: {
                    Text("Join").font(.system(size: 11, weight: .semibold)).foregroundStyle(.black.opacity(0.88)).padding(.horizontal, 9).frame(height: 20).background(Capsule().fill(.white))
                }.buttonStyle(.plain)
            }
            Text(item.allDay ? "All day" : live ? "Now" : item.start.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 11.5)).monospacedDigit().foregroundStyle(live ? Ink.green : Ink.tertiary)
        }
        .padding(.leading, 6).padding(.trailing, 8).frame(height: 32).hoverRow()
        .onHover { hovering = $0 }
        .onTapGesture { store.open(item) }
        .accessibilityElement(children: .contain)
    }
}

private struct ReminderRow: View {
    var item: AgendaItem
    var store: CalendarStore
    var body: some View {
        HStack(spacing: 6) {
            RingButton(label: "Complete \(item.title)") { withAnimation(.snappy(duration: 0.25)) { store.complete(item) } }
            Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            Spacer(minLength: 6)
            let late = item.start < Calendar.current.startOfDay(for: Date())
            Text(late || item.allDay ? Format.due(item.start) : item.start.formatted(date: .omitted, time: .shortened)).font(.system(size: 11)).monospacedDigit().foregroundStyle(late ? Ink.orange : Ink.tertiary)
        }
        .padding(.leading, 6).padding(.trailing, 8).frame(height: 32).hoverRow()
        .onTapGesture { store.open(item) }
    }
}

struct AccountsView: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var agent: AgentRunner
    @State private var expanded: String?

    var body: some View {
        TimelineView(.everyMinute) { _ in
            VStack(alignment: .leading, spacing: 1) {
                SectionHeader(section: .accounts) {
                    if store.isRefreshing { ProgressView().controlSize(.mini).scaleEffect(0.7).frame(width: 14, height: 14) }
                    else { IconButton(symbol: "arrow.clockwise", label: "Refresh", size: 10) { store.refresh(ifOlderThan: 0) } }
                }
                if store.accounts.isEmpty {
                    Text(store.isRefreshing ? "Looking for accounts" : "No Claude Code, Codex or Antigravity found").font(.system(size: 12.5)).foregroundStyle(Ink.tertiary).padding(.horizontal, 8).frame(height: 28)
                }
                ForEach(store.accounts) { account in
                    row(account)
                }
            }
        }
    }

    private func row(_ account: AccountUsage) -> some View {
        let left = account.left(), open = expanded == account.id
        return VStack(spacing: 0) {
            HStack(spacing: 7) {
                ProviderIcon(provider: account.provider)
                VStack(alignment: .leading, spacing: 1) {
                    Text(store.name(account)).font(.system(size: 12.5, weight: .medium)).lineLimit(1).truncationMode(.middle)
                    Text(detail(account)).font(.system(size: 10.5)).monospacedDigit().foregroundStyle(Ink.tertiary).lineLimit(1)
                }
                Spacer(minLength: 8)
                TickBar(value: left ?? 0, color: Ink.of(account.provider)).frame(width: 104, height: 14)
                Text(left.map { "\(Int(($0 * 100).rounded(.down)))%" } ?? "–").font(.system(size: 11.5, weight: .medium)).monospacedDigit()
                    .foregroundStyle((left ?? 0) > 0.1 ? Ink.secondary : Ink.tertiary).frame(width: 34, alignment: .trailing)
            }
            .padding(.horizontal, 7).frame(height: 40).opacity((left ?? 0) > 0.005 ? 1 : 0.6)
            if open {
                VStack(alignment: .leading, spacing: 7) {
                    if !account.plan.isEmpty { Text("\(account.provider.title == account.plan ? "" : account.provider.title + " ")\(account.plan)").foregroundStyle(Ink.secondary) }
                    ForEach(account.windows, id: \.label) { window in
                        HStack(spacing: 8) {
                            Text(window.label).foregroundStyle(Ink.secondary).frame(width: 34, alignment: .leading)
                            Text(window.resetsAt.map { $0 > Date() ? "resets in \(Format.duration($0.timeIntervalSinceNow))" : "" } ?? "").foregroundStyle(Ink.tertiary)
                            Spacer()
                            TickBar(value: window.left(), color: Ink.of(account.provider).opacity(0.75)).frame(width: 104, height: 8)
                            Text("\(Int((window.left() * 100).rounded(.down)))%").foregroundStyle(Ink.tertiary).frame(width: 34, alignment: .trailing)
                        }
                    }
                }
                .font(.system(size: 11)).monospacedDigit().padding(.leading, 34).padding(.trailing, 7).padding(.top, 2).padding(.bottom, 9).transition(.opacity)
            }
        }
        .hoverRow(active: open)
        .onTapGesture { withAnimation(.snappy(duration: 0.22)) { expanded = open ? nil : account.id } }
        .contextMenu {
            if account.provider != .antigravity { Button("Use for agent") { agent.accountID = account.id } }
            Button("Rename") { rename(account) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(account.provider.title), \(store.name(account)), \(left.map { "\(Int($0 * 100)) percent left" } ?? "no reading"), \(detail(account))")
        .accessibilityAddTraits(.isButton)
    }

    private func detail(_ account: AccountUsage) -> String {
        guard let window = account.tightest() else { return account.signedOut == true ? "Sign in again" : "No reading yet" }
        let left = window.left()
        let wait = window.resetsAt.flatMap { $0 > Date() ? Format.duration($0.timeIntervalSinceNow) : nil }
        if left > 0.995 { return "Full" }
        if left < 0.005 { return "Back in \(wait ?? "a while")" }
        return "\(window.label)\(wait.map { " resets in \($0)" } ?? " limit")"
    }

    private func rename(_ account: AccountUsage) {
        let alert = NSAlert(), field = NSTextField(string: store.name(account))
        alert.messageText = "Name this account"
        field.frame = NSRect(x: 0, y: 0, width: 220, height: 24)
        alert.accessoryView = field
        alert.addButton(withTitle: "Save"); alert.addButton(withTitle: "Cancel"); alert.addButton(withTitle: "Use original")
        alert.window.level = .screenSaver
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn: store.rename(account.id, field.stringValue)
        case .alertThirdButtonReturn: store.rename(account.id, "")
        default: break
        }
    }
}

struct ActivityView: View {
    @ObservedObject var store: ActivityStore
    @AppStorage("activityMode") private var mode = "apps"
    @State private var hovered: (day: Int, hour: Int)?

    var body: some View {
        let apps = mode == "apps", grid = apps ? store.log.grid() : store.agentGrid
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(section: .activity) {
                HStack(spacing: 10) {
                    tab("Apps", "apps"); tab("Agents", "agents")
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                heatmap(grid, ceiling: apps ? 3_600 : nil)
                Text(caption(grid, apps: apps)).font(.system(size: 11)).monospacedDigit().foregroundStyle(Ink.tertiary)
                if apps { topApps }
            }.padding(.horizontal, 8)
        }
    }

    private func tab(_ title: String, _ value: String) -> some View {
        Button { mode = value } label: { Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(mode == value ? Ink.primary : Ink.tertiary).contentShape(Rectangle()) }
            .buttonStyle(.plain).accessibilityAddTraits(mode == value ? .isSelected : [])
    }

    private func heatmap(_ grid: WeekGrid, ceiling: Double?) -> some View {
        GeometryReader { proxy in
            let gap: CGFloat = 3, side = (proxy.size.width - gap * 23) / 24
            Canvas { context, _ in
                for day in 0..<7 {
                    for hour in 0..<24 {
                        let level = grid.level(day: day, hour: hour, ceiling: ceiling)
                        let path = Path(roundedRect: CGRect(x: CGFloat(hour) * (side + gap), y: CGFloat(day) * (side + gap), width: side, height: side), cornerRadius: 2.5)
                        context.fill(path, with: .color(level == 0 ? .white.opacity(0.06) : Ink.pink.opacity([0, 0.24, 0.46, 0.72, 1][level])))
                        if hovered?.day == day, hovered?.hour == hour { context.stroke(path, with: .color(.white.opacity(0.8)), lineWidth: 1) }
                    }
                }
            }
            .onContinuousHover { phase in
                if case .active(let point) = phase {
                    let day = Int(point.y / (side + gap)), hour = Int(point.x / (side + gap))
                    hovered = (0..<7).contains(day) && (0..<24).contains(hour) ? (day, hour) : nil
                } else { hovered = nil }
            }
        }
        .aspectRatio(24.0 / 7.0, contentMode: .fit)
        .accessibilityElement().accessibilityLabel("Last seven days by hour. " + caption(grid, apps: ceiling != nil))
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
        let top = store.log.topApps(), most = top.first?.seconds ?? 1
        return VStack(spacing: 6) {
            ForEach(top, id: \.app) { entry in
                let app = AppIcon.app(entry.app)
                HStack(spacing: 8) {
                    if let icon = app?.icon { Image(nsImage: icon).resizable().frame(width: 16, height: 16) }
                    Text(app?.name ?? entry.app.components(separatedBy: ".").last ?? entry.app).font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1).frame(width: 110, alignment: .leading)
                    GeometryReader { proxy in Capsule().fill(Ink.pink.opacity(0.75)).frame(width: max(3, proxy.size.width * entry.seconds / most), height: 3).frame(maxHeight: .infinity) }
                    Text(Format.duration(entry.seconds)).font(.system(size: 11)).monospacedDigit().foregroundStyle(Ink.tertiary).frame(width: 48, alignment: .trailing)
                }.frame(height: 18)
            }
        }
    }
}
