import MarginCore
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    let tasks: TaskStore
    let usage: UsageStore
    let calendar: CalendarStore
    let activity: ActivityStore
    let agent: AgentRunner
    let focus: FocusTimer
    let sessions: SessionStore
    let drafts = DraftStore()
    let reminders: RemindersBridge
    @Published var isOpen = false
    @Published var pinned = false
    /// Bumped to move the keyboard into "Add a task".
    @Published var addRequest = 0
    @Published var needsTrust = false
    var openSettings: () -> Void = {}
    var close: () -> Void = {}

    init() {
        tasks = TaskStore(); usage = UsageStore(); calendar = CalendarStore(); activity = ActivityStore()
        focus = FocusTimer(tasks: tasks)
        agent = AgentRunner(usage: usage)
        sessions = SessionStore()
        reminders = RemindersBridge(store: calendar.store, tasks: tasks)
    }

    func refresh() {
        calendar.reload(); usage.refresh(); activity.refresh(); agent.loadFolders()
        sessions.refresh(); drafts.tidy(); reminders.sync(); tasks.beginTurn()
        needsTrust = !isDemo && Preferences.shared.openOnClick && !ClockTrigger.isTrusted
    }
}

struct PanelView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var preferences = Preferences.shared

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    SummaryView(model: model, tasks: model.tasks, calendar: model.calendar, focus: model.focus).arrive(0)
                    if model.needsTrust { TrustCard().arrive(1) }
                    SetAside(model: model, sessions: model.sessions, drafts: model.drafts)
                    ForEach(Array(preferences.visible.enumerated()), id: \.element) { index, section in
                        Group { switch section {
                        case .tasks: TasksView(model: model, store: model.tasks, focus: model.focus)
                        case .today: TodayView(store: model.calendar)
                        case .accounts: AccountsView(store: model.usage, agent: model.agent)
                        case .activity: ActivityView(store: model.activity)
                        } }.arrive(index + 1)
                    }
                }
                .padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 24)
            }
            .mask(VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 24) })
            if preferences.agentEnabled {
                AgentView(model: model, agent: model.agent, usage: model.usage).padding(10).arrive(5)
            }
        }
        .foregroundStyle(Ink.primary)
        .environment(\.revealed, model.isOpen)
        .background { shortcuts }
        .onExitCommand { model.close() }
    }

    private var shortcuts: some View {
        ZStack {
            Button("Add a task") { model.addRequest += 1 }.keyboardShortcut("n")
            Button("Undo") { model.tasks.undo() }.keyboardShortcut("z")
            Button("Settings") { model.openSettings() }.keyboardShortcut(",")
            Button("Close") { model.close() }.keyboardShortcut("w")
            Button("Blur everything") { Privacy.shared.toggleAll() }.keyboardShortcut("b")
            Button("Keep open") { model.pinned.toggle() }.keyboardShortcut("p")
        }
        .opacity(0).accessibilityHidden(true)
    }
}

/// The day in one sentence. Quiet words stay gray, facts stand out.
struct SummaryView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var tasks: TaskStore
    @ObservedObject var calendar: CalendarStore
    @ObservedObject var focus: FocusTimer
    @ObservedObject var preferences = Preferences.shared
    @ObservedObject private var privacy = Privacy.shared

    var body: some View {
        TimelineView(.everyMinute) { _ in
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 0) {
                    Text(Date().formatted(.dateTime.weekday(.wide))).foregroundStyle(Ink.primary)
                    Text(" " + Date().formatted(.dateTime.day().month(.wide))).foregroundStyle(Ink.tertiary)
                    Spacer()
                    IconButton(symbol: privacy.all ? "eye.slash" : "eye", label: privacy.all ? privacy.inCall ? "Blurred during your call. Show all" : "Show all" : "Blur everything", color: privacy.all ? Ink.primary : Ink.tertiary) { privacy.toggleAll() }
                    IconButton(symbol: model.pinned ? "pin.fill" : "pin", label: "Keep open", color: model.pinned ? Ink.primary : Ink.tertiary) { model.pinned.toggle() }
                    IconButton(symbol: "slider.horizontal.3", label: "Settings") { model.openSettings() }
                }
                .font(.system(size: 12, weight: .medium)).frame(height: 22)
                sentence.font(.system(size: 20, weight: .semibold)).tracking(-0.45).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                if focus.isRunning { FocusBar(focus: focus, live: model.isOpen).veil(focus.taskID.map { "task:\($0)" } ?? "focus", in: .tasks) }
            }
        }
        .padding(.leading, 8)
    }

    private func dim(_ text: String) -> Text { Text(text).foregroundStyle(Ink.tertiary) }
    private func fact(_ symbol: String, _ text: String) -> Text {
        Text(Image(systemName: symbol)).font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.primary) + Text("\u{00A0}\(text)").foregroundStyle(Ink.primary)
    }
    private func counted(_ count: Int, _ word: String) -> String { "\(count)\u{00A0}\(word)\(count == 1 ? "" : "s")" }

    private var sentence: Text {
        let hour = Calendar.current.component(.hour, from: Date())
        let greeting = (5..<12).contains(hour) ? "Good morning" : (12..<18).contains(hour) ? "Good afternoon" : "Good evening"
        let open = tasks.arranged.count
        let meetings = calendar.meetingsLeft
        var text = dim(greeting) + (preferences.name.isEmpty ? dim(". ") : dim(", ") + Text(preferences.name).foregroundStyle(Ink.primary) + dim(". "))
        let work = fact("checkmark.square", counted(open, "task"))
        switch (meetings.count, open) {
        case (0, 0): text = text + dim("Nothing is waiting for you.")
        case (0, _): text = text + dim("You have ") + work + dim(calendar.needsAccess ? " open." : " open and no meetings left today.")
        case (let count, 0): text = text + dim("You have ") + fact("calendar", counted(count, "meeting")) + dim(" left today.")
        case (let count, _): text = text + dim("You have ") + fact("calendar", counted(count, "meeting")) + dim(" and ") + work + dim(" today.")
        }
        if let next = meetings.first {
            let wait = next.start.timeIntervalSinceNow
            let title = privacy.hides("day:\(next.id)", in: .today) ? "Your next one" : next.title
            if wait <= 0 { text = text + dim(" ") + Text(title).foregroundStyle(Ink.primary) + dim(" is on now.") }
            else if wait < 3_600 { text = text + dim(" ") + Text(title).foregroundStyle(Ink.primary) + dim(" starts in \(max(1, Int((wait / 60).rounded())))\u{00A0}min.") }
        }
        return text
    }
}

struct FocusBar: View {
    @ObservedObject var focus: FocusTimer
    var live: Bool
    var body: some View {
        TimelineView(.periodic(from: .now, by: live ? 1 : 60)) { _ in
            let left = max(0, focus.endsAt.timeIntervalSinceNow)
            HStack(spacing: 8) {
                ProgressRing(progress: focus.length > 0 ? 1 - left / focus.length : 0)
                Text(focus.title).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                Spacer()
                Text(String(format: "%d:%02d", Int(left) / 60, Int(left) % 60)).font(.system(size: 12.5, weight: .medium)).monospacedDigit().foregroundStyle(Ink.secondary)
                IconButton(symbol: "stop.fill", label: "Stop focus", size: 9) { focus.stop() }
            }
            .padding(.leading, 10).padding(.trailing, 6).frame(height: 36).glass(11)
        }
        .padding(.trailing, 8)
    }
}

struct TrustCard: View {
    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Open Margin from the clock").font(.system(size: 12.5, weight: .medium))
                Text("Turn on Margin under Accessibility.").font(.system(size: 11)).foregroundStyle(Ink.secondary)
            }
            Spacer()
            Button { ClockTrigger.askForTrust() } label: {
                Text("Allow").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Ink.inverse).padding(.horizontal, 11).frame(height: 24).background(Capsule().fill(Ink.primary))
            }.buttonStyle(.plain)
        }
        .padding(10).glass(12).padding(.horizontal, 4)
    }
}
