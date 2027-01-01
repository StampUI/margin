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
    /// Accessibility was on before and is off now.
    @Published var lostTrust = false
    /// Bumped when the date, the time zone or the Mac's sleep changes what "today" means. Views that show the day can read it.
    @Published var today = Date()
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
        calendar.reload(); usage.panelOpened(); activity.refresh(); agent.loadFolders()
        sessions.refresh(); drafts.tidy(); reminders.sync(); tasks.beginTurn()
        needsTrust = !isDemo && Preferences.shared.openOnClick && !ClockTrigger.isTrusted
    }

    /// A new day began, the time zone changed, or the Mac woke up.
    func dayChanged() {
        if !Env.headless { calendar.resetMonth(); calendar.reload() }
        tasks.beginTurn()
        sessions.refresh()
        today = Date()
    }
}
