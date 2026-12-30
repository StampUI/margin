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
