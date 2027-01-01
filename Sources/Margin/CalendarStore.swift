import AppKit
import EventKit
import MarginCore

struct AgendaItem: Identifiable, Equatable {
    var id: String
    var title: String
    var start: Date
    var end: Date
    var allDay = false
    var color: NSColor
    var link: URL?
    var isReminder = false
}

@MainActor
final class CalendarStore: ObservableObject {
    @Published private(set) var events: [AgendaItem] = []
    @Published private(set) var reminders: [AgendaItem] = []
    /// True when `events` belong to tomorrow because today is over.
    @Published private(set) var showsTomorrow = false
    @Published private(set) var needsAccess = false
    /// The month on screen, and what is on each of its days.
    @Published private(set) var month = MonthGrid(containing: isDemo ? Demo.now : Date())
    @Published private(set) var days: [Date: [AgendaItem]] = [:]
    /// The day whose events are listed under the month.
    @Published var day: Date?
    private var loading: Task<Void, Never>?
    let store = EKEventStore()

    init() {
        if isDemo { events = Demo.events; loadMonth(); return }
        // Headless measurements never touch the calendar or ask for access.
        if Env.headless { return }
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reload() }
        }
        reload()
    }

    var meetingsLeft: [AgendaItem] { showsTomorrow ? [] : events.filter { !$0.allDay && $0.end > Date() } }

    func requestAccess() {
        if EKEventStore.authorizationStatus(for: .event) == .denied {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") { NSWorkspace.shared.open(url) }
            return
        }
        Task {
            _ = try? await store.requestFullAccessToEvents()
            _ = try? await store.requestFullAccessToReminders()
            reload()
        }
    }

    func reload() {
        guard !isDemo, !Env.headless else { return }
        needsAccess = EKEventStore.authorizationStatus(for: .event) != .fullAccess
        let calendar = Calendar.current, now = Date(), today = calendar.startOfDay(for: now)
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: today),
              let dayAfter = calendar.date(byAdding: .day, value: 2, to: today) else { return }
        if !needsAccess {
            let left = fetch(today, tomorrow).filter { $0.end > now }
            showsTomorrow = left.isEmpty
            events = left.isEmpty ? fetch(tomorrow, dayAfter) : left
        }
        loadMonth()
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return }
        let ours = Preferences.shared.syncReminders ? [Preferences.shared.remindersList] : []
        store.fetchReminders(matching: store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: tomorrow, calendars: nil)) { found in
            let items = (found ?? []).compactMap { reminder -> AgendaItem? in
                guard !ours.contains(reminder.calendar?.calendarIdentifier ?? ""), let due = reminder.dueDateComponents.flatMap({ calendar.date(from: $0) }) else { return nil }
                return AgendaItem(id: reminder.calendarItemIdentifier, title: reminder.title ?? "", start: due, end: due,
                                  allDay: reminder.dueDateComponents?.hour == nil, color: reminder.calendar.color, isReminder: true)
            }.sorted { $0.start > $1.start }
            Task { @MainActor in self.reminders = items }
        }
    }

    // MARK: The month

    func show(_ date: Date) {
        let next = MonthGrid(containing: date)
        guard next != month else { return }
        month = next
        loadMonth()
    }

    /// Lists a day, and turns to its month. The same day again closes the list.
    func pick(_ date: Date) {
        day = day == date ? nil : date
        show(date)
    }

    /// The panel closed: next time it opens on this month again.
    func resetMonth() {
        if day != nil { day = nil }
        show(Date())
    }

    /// Six weeks of events can take a moment, so they are read away from the main thread. Days already known stay until then.
    private func loadMonth() {
        let grid = month, range = grid.first...grid.last
        if isDemo { days = Self.byDay(Demo.month, range); return }
        guard !Env.headless, !needsAccess, Preferences.shared.visible.contains(.calendar),
              let end = Calendar.current.date(byAdding: .day, value: 1, to: grid.last) else { if !days.isEmpty { days = [:] }; return }
        loading?.cancel()
        loading = Task {
            let found = await Task.detached(priority: .userInitiated) { [store] in Self.byDay(Self.fetch(store, grid.first, end), range) }.value
            if !Task.isCancelled { days = found }
        }
    }

    private nonisolated static func byDay(_ items: [AgendaItem], _ range: ClosedRange<Date>) -> [Date: [AgendaItem]] {
        items.reduce(into: [:]) { days, item in
            for day in MonthGrid.days(from: item.start, to: item.end, within: range) { days[day, default: []].append(item) }
        }
    }

    private func fetch(_ from: Date, _ to: Date) -> [AgendaItem] { Self.fetch(store, from, to) }

    private nonisolated static func fetch(_ store: EKEventStore, _ from: Date, _ to: Date) -> [AgendaItem] {
        store.events(matching: store.predicateForEvents(withStart: from, end: to, calendars: nil))
            .filter { event in event.status != .canceled && event.attendees?.first { $0.isCurrentUser }?.participantStatus != .declined }
            .sorted { ($0.isAllDay ? 0 : 1, $0.startDate) < ($1.isAllDay ? 0 : 1, $1.startDate) }
            .map { AgendaItem(id: "\($0.eventIdentifier ?? UUID().uuidString)-\($0.startDate.timeIntervalSince1970)", title: $0.title ?? "", start: $0.startDate,
                              end: $0.endDate, allDay: $0.isAllDay, color: $0.calendar.color, link: MeetingLink.find(in: [$0.url?.absoluteString, $0.location, $0.notes])) }
    }

    func complete(_ item: AgendaItem) {
        guard let reminder = store.calendarItem(withIdentifier: item.id) as? EKReminder else { return }
        reminder.isCompleted = true
        do { try store.save(reminder, commit: true) } catch { NSSound.beep(); return }
        reminders.removeAll { $0.id == item.id }
    }

    func open(_ item: AgendaItem) {
        let id = item.isReminder ? "com.apple.reminders" : "com.apple.iCal"
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
        NSWorkspace.shared.openApplication(at: app, configuration: .init())
    }
}
