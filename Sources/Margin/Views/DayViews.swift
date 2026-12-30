import MarginCore
import SwiftUI

private extension View {
    /// A row with no menu of its own: right-click blurs it.
    func veiledRow(_ key: String, in section: PanelSection? = nil) -> some View { veil(key, in: section).contextMenu { VeilButton(key: key) } }
}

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
                    ForEach(store.reminders.prefix(3)) { item in ReminderRow(item: item, store: store).veiledRow("day:\(item.id)", in: .today) }
                    ForEach(store.events.prefix(4)) { item in EventRow(item: item, store: store, tomorrow: store.showsTomorrow).veiledRow("day:\(item.id)", in: .today) }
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
                    Text("Join").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.inverse).padding(.horizontal, 9).frame(height: 20).background(Capsule().fill(Ink.primary))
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

/// Agents that stopped to ask something, in any app. Takes no space when nobody waits.
struct WaitingView: View {
    @ObservedObject var store: SessionStore
    var body: some View {
        if !store.waiting.isEmpty {
            TimelineView(.everyMinute) { _ in
                VStack(spacing: 0) { ForEach(store.waiting) { row($0) } }
            }
            .glass(12).transition(.opacity)
        }
    }

    private func row(_ item: SessionStore.Item) -> some View {
        let minutes = Date().timeIntervalSince(item.since)
        return HStack(spacing: 7) {
            AppIcon(id: item.app)
            Text(item.session.name).font(.system(size: 13, weight: .medium)).lineLimit(1).truncationMode(.middle).layoutPriority(1)
            Text(item.session.reason).font(.system(size: 12.5)).foregroundStyle(Ink.tertiary).lineLimit(1)
            Spacer(minLength: 6)
            Text(minutes < 60 ? "now" : Format.duration(minutes)).font(.system(size: 11)).monospacedDigit().foregroundStyle(Ink.orange)
        }
        .padding(.leading, 7).padding(.trailing, 10).frame(height: 38).hoverRow()
        .onTapGesture { store.open(item) }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .veiledRow("agent:\(item.session.folder)")
    }
}

/// What waits for the user, close together. Takes no room when nothing does.
struct SetAside: View {
    let model: AppModel
    @ObservedObject var sessions: SessionStore
    @ObservedObject var drafts: DraftStore
    var body: some View {
        if !sessions.waiting.isEmpty || !drafts.drafts.isEmpty {
            VStack(spacing: 6) { WaitingView(store: sessions); DraftsView(model: model, store: drafts) }
        }
    }
}

/// Text that was put away in the middle of typing. A click puts it back where the cursor is.
struct DraftsView: View {
    let model: AppModel
    @ObservedObject var store: DraftStore
    var body: some View {
        if !store.drafts.isEmpty {
            TimelineView(.everyMinute) { _ in
                VStack(spacing: 0) { ForEach(store.drafts.prefix(4)) { DraftRow(draft: $0, model: model, store: store) } }
            }
            .glass(12).transition(.opacity)
        }
    }
}

private struct DraftRow: View {
    var draft: Draft
    let model: AppModel
    let store: DraftStore
    @State private var hovering = false

    var body: some View {
        let used = draft.usedAt != nil
        HStack(spacing: 7) {
            AppIcon(id: draft.app)
            Text(draft.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            Spacer(minLength: 6)
            if hovering { IconButton(symbol: "xmark", label: "Delete", size: 9) { withAnimation(.snappy(duration: 0.2)) { store.delete(draft.id) } } }
            else { Text(used ? "put back" : "parked").font(.system(size: 11)).foregroundStyle(Ink.tertiary) }
        }
        .padding(.leading, 7).padding(.trailing, hovering ? 5 : 10).frame(height: 38).opacity(used ? 0.55 : 1).hoverRow()
        .onHover { hovering = $0 }
        .onTapGesture { model.close(); store.putBack(draft.id, after: 0.35) }
        .contextMenu {
            Button("Put back") { model.close(); store.putBack(draft.id, after: 0.35) }
            Button("Copy") { store.copy(draft.id) }
            VeilButton(key: "park:\(draft.id)")
            Button("Make it a task") { if model.tasks.add(draft.title) != nil { store.delete(draft.id) } }
            Divider()
            Button("Delete", role: .destructive) { store.delete(draft.id) }
        }
        .help(String(draft.text.prefix(600)))
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityLabel("Parked text: \(draft.title)")
        .veil("park:\(draft.id)")
    }
}

private struct AppIcon: View {
    var id: String?
    @ObservedObject private var icons = AppIcons.shared
    var body: some View {
        if let id, let icon = icons[id]?.icon { Image(decorative: icon, scale: 2).resizable().interpolation(.high).frame(width: 20, height: 20) }
        else { ProviderIcon(provider: .claude) }
    }
}

struct AccountsView: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var agent: AgentRunner
    @State private var expanded: String?
    @State private var showAll = false

    /// Most room first. Spent and signed-out accounts wait behind "more".
    private var ranked: [AccountUsage] {
        store.accounts.enumerated().sorted { (rank($0.element), -$0.offset) > (rank($1.element), -$1.offset) }.map(\.element)
    }
    private func rank(_ account: AccountUsage) -> Double { ((account.left() ?? -1) * 100).rounded() }

    var body: some View {
        TimelineView(.everyMinute) { _ in
            let all = ranked, ready = all.filter { ($0.left() ?? 0) > 0.005 }.prefix(4), rest = all.count - ready.count
            VStack(alignment: .leading, spacing: 1) {
                SectionHeader(section: .accounts) {
                    if store.isRefreshing { ProgressView().controlSize(.mini).scaleEffect(0.7).frame(width: 14, height: 14) }
                    else { IconButton(symbol: "arrow.clockwise", label: "Refresh", size: 10) { store.refresh(ifOlderThan: 0) } }
                }
                if store.accounts.isEmpty {
                    Text(store.isRefreshing ? "Looking for accounts" : "No Claude Code, Codex or Antigravity found").font(.system(size: 12.5)).foregroundStyle(Ink.tertiary).padding(.horizontal, 8).frame(height: 28)
                }
                ForEach(showAll ? all : Array(ready)) { account in row(account).veil("account:\(account.id)", in: .accounts).transition(.opacity) }
                if rest > 0 {
                    Button { withAnimation(.snappy(duration: 0.25)) { showAll.toggle() } } label: {
                        Text(showAll ? "Show less" : "\(rest) more").font(.system(size: 11.5)).foregroundStyle(Ink.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 34).frame(height: 24).contentShape(Rectangle())
                    }.buttonStyle(.plain)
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
                    Text(detail(account)).font(.system(size: 10.5)).monospacedDigit().foregroundStyle(store.runsOut(account) == nil ? Ink.tertiary : Ink.orange).lineLimit(1)
                }
                Spacer(minLength: 8)
                TickBar(value: left ?? 0, color: Ink.of(account.provider)).frame(width: 112, height: 15)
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
            VeilButton(key: "account:\(account.id)")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(account.provider.title), \(store.name(account)), \(left.map { "\(Int($0 * 100)) percent left" } ?? "no reading"), \(detail(account))")
        .accessibilityAddTraits(.isButton)
    }

    private func detail(_ account: AccountUsage) -> String {
        guard let window = account.tightest() else { return account.signedOut == true ? "Sign in again" : "No reading yet" }
        let left = window.left()
        let wait = window.resetsAt.flatMap { $0 > Date() ? Format.duration($0.timeIntervalSinceNow) : nil }
        if let end = store.runsOut(account) { return "Runs out around \(clock(end))" }
        if left > 0.995 { return "Full" }
        if left < 0.005 { return "Back in \(wait ?? "a while")" }
        return "\(window.label)\(wait.map { " resets in \($0)" } ?? " limit")"
    }

    /// Rounded to ten minutes: it is an estimate.
    private func clock(_ date: Date) -> String {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 600).rounded() * 600).formatted(date: .omitted, time: .shortened)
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
