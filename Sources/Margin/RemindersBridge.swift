import AppKit
import Combine
import EventKit
import MarginCore

/// Carries tasks to and from one Apple Reminders list. iCloud does the rest, so there is no server.
/// The decisions are made by `ReminderSync`; this only reads and writes.
@MainActor
final class RemindersBridge: ObservableObject {
    static let listName = "Margin"
    /// Something the user can act on, in plain words. Nil when sync is fine.
    @Published var problem: String?
    private let store: EKEventStore
    private let tasks: TaskStore
    private var state = Disk.load(ReminderSync.State.self, "reminders.json") ?? ReminderSync.State()
    private var bag = Set<AnyCancellable>()
    private var running = false, again = false

    init(store: EKEventStore, tasks: TaskStore) {
        self.store = store; self.tasks = tasks
        guard !isDemo, !Env.headless else { return }
        NotificationCenter.default.publisher(for: .EKEventStoreChanged, object: store).map { _ in () }
            .merge(with: tasks.$tasks.map { _ in () })
            .debounce(for: .seconds(1), scheduler: DispatchQueue.main)
            .sink { [weak self] in self?.sync() }.store(in: &bag)
        Preferences.shared.$syncReminders.dropFirst().removeDuplicates().filter { $0 }.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.start() }.store(in: &bag)
    }

    private func start() {
        Task {
            guard (try? await store.requestFullAccessToReminders()) == true else {
                Preferences.shared.syncReminders = false
                problem = "Margin has no access to Reminders. Turn it on in System Settings, Privacy & Security, Reminders."
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders")!)
                return
            }
            if list == nil {
                let known = store.calendars(for: .reminder).first { $0.title == Self.listName && $0.allowsContentModifications }
                if let made = known ?? makeList() { Preferences.shared.remindersList = made.calendarIdentifier; state = .init(); Disk.save(state, "reminders.json") }
                else {
                    Preferences.shared.syncReminders = false
                    problem = "Margin could not create its list in Reminders. Open Reminders, check that an account such as iCloud is on, and try again."
                    return
                }
            }
            problem = nil
            sync()
        }
    }

    private var list: EKCalendar? { store.calendar(withIdentifier: Preferences.shared.remindersList) }

    private func makeList() -> EKCalendar? {
        guard let source = store.defaultCalendarForNewReminders()?.source else { return nil }
        let list = EKCalendar(for: .reminder, eventStore: store)
        list.title = Self.listName; list.source = source; list.cgColor = CGColor(red: 0.42, green: 0.80, blue: 0.60, alpha: 1)
        return (try? store.saveCalendar(list, commit: true)) == nil ? nil : list
    }

    func sync() {
        guard !isDemo, Preferences.shared.syncReminders, EKEventStore.authorizationStatus(for: .reminder) == .fullAccess, let list else { return }
        guard !running else { again = true; return }
        running = true
        store.fetchReminders(matching: store.predicateForReminders(in: [list])) { found in
            let remote = found?.map { ReminderSync.Remote(id: $0.calendarItemIdentifier, title: $0.title ?? "", due: Self.day($0), done: $0.isCompleted) }
            Task { @MainActor in
                if let remote { self.apply(remote, in: list) }
                self.running = false
                if self.again { self.again = false; self.sync() }
            }
        }
    }

    private func apply(_ remote: [ReminderSync.Remote], in list: EKCalendar) {
        var plan = ReminderSync.plan(tasks: tasks.tasks, remote: remote, state: state)
        for change in plan.update {
            guard let reminder = store.calendarItem(withIdentifier: change.id) as? EKReminder else { continue }
            reminder.title = change.title
            // Same day: leave a time the user set on the phone alone.
            if Self.day(reminder) != change.due { reminder.dueDateComponents = change.due.map(Self.components) }
            if reminder.isCompleted != change.done { reminder.isCompleted = change.done }
            try? store.save(reminder, commit: false)
        }
        for id in plan.remove { if let reminder = store.calendarItem(withIdentifier: id) as? EKReminder { try? store.remove(reminder, commit: false) } }
        for task in plan.create {
            let reminder = EKReminder(eventStore: store)
            reminder.calendar = list; reminder.title = task.title; reminder.dueDateComponents = task.due.map(Self.components)
            if (try? store.save(reminder, commit: false)) != nil { plan.state.link(reminder.calendarItemIdentifier, to: task) }
        }
        if !plan.update.isEmpty || !plan.remove.isEmpty || !plan.create.isEmpty {
            // Nothing was written: keep the old agreement and try again on the next change.
            do { try store.commit() } catch { store.reset(); return }
        }
        if plan.state != state { state = plan.state; Disk.save(state, "reminders.json") }
        if plan.tasks != tasks.tasks { tasks.merge(plan.tasks) }
    }

    nonisolated private static func day(_ reminder: EKReminder) -> Date? {
        reminder.dueDateComponents.flatMap { Calendar.current.date(from: $0) }.map { Calendar.current.startOfDay(for: $0) }
    }
    private static func components(_ date: Date) -> DateComponents { Calendar.current.dateComponents([.year, .month, .day], from: date) }
}
