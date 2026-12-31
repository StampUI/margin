import Foundation

public struct Step: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var done: Bool

    public init(id: UUID = UUID(), title: String, done: Bool = false) {
        self.id = id; self.title = title; self.done = done
    }

    /// A missing or new field must never make every task vanish.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
    }
}

public struct TaskItem: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var steps: [Step]
    public var due: Date? {
        // The zone the day was picked in, so it keeps its calendar day when the Mac travels.
        didSet { if due != oldValue { dueZone = due == nil ? nil : TimeZone.current.identifier } }
    }
    /// Time zone `due` was stored in. Nil for tasks made before this existed: they are read in the current zone.
    public var dueZone: String?
    public var createdAt: Date
    /// Last time the user did anything with this task. Drives resurfacing.
    public var touchedAt: Date
    public var doneAt: Date?
    public var focusSeconds: Double
    /// Set while someone else has to act. The task stays out of the list until `waitUntil`.
    public var waitUntil: Date?
    public var waitingOn: String?
    /// When this task last took the place kept for a forgotten one.
    public var turnAt: Date?

    public init(id: UUID = UUID(), title: String, steps: [Step] = [], due: Date? = nil, dueZone: String? = nil,
                createdAt: Date = Date(), touchedAt: Date? = nil, doneAt: Date? = nil, focusSeconds: Double = 0) {
        self.id = id; self.title = title; self.steps = steps; self.due = due; self.dueZone = dueZone
        self.createdAt = createdAt; self.touchedAt = touchedAt ?? createdAt
        self.doneAt = doneAt; self.focusSeconds = focusSeconds
    }

    /// Only `id` and `title` are required. Every other field falls back to a default, and unknown fields are ignored.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        steps = (try? c.decodeIfPresent([Step].self, forKey: .steps)) ?? []
        due = try? c.decodeIfPresent(Date.self, forKey: .due)
        dueZone = try? c.decodeIfPresent(String.self, forKey: .dueZone)
        createdAt = (try? c.decodeIfPresent(Date.self, forKey: .createdAt)) ?? Date()
        touchedAt = (try? c.decodeIfPresent(Date.self, forKey: .touchedAt)) ?? createdAt
        doneAt = try? c.decodeIfPresent(Date.self, forKey: .doneAt)
        focusSeconds = (try? c.decodeIfPresent(Double.self, forKey: .focusSeconds)) ?? 0
        waitUntil = try? c.decodeIfPresent(Date.self, forKey: .waitUntil)
        waitingOn = try? c.decodeIfPresent(String.self, forKey: .waitingOn)
        turnAt = try? c.decodeIfPresent(Date.self, forKey: .turnAt)
    }

    /// The due day as the start of that calendar day in `calendar`'s zone.
    /// A day picked in another zone keeps its year, month and day instead of sliding by the zone difference.
    public func dueStart(calendar: Calendar = .current) -> Date? {
        guard let due else { return nil }
        guard let id = dueZone, let zone = TimeZone(identifier: id), zone != calendar.timeZone else { return due }
        var origin = calendar
        origin.timeZone = zone
        return calendar.date(from: origin.dateComponents([.year, .month, .day], from: due)) ?? due
    }

    /// Past due only once the due day has ended. A task due today is not late.
    public func isLate(now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let start = dueStart(calendar: calendar) else { return false }
        return start < calendar.startOfDay(for: now)
    }

    public var progress: Double {
        steps.isEmpty ? 0 : Double(steps.filter(\.done).count) / Double(steps.count)
    }

    public var openSteps: Int { steps.filter { !$0.done }.count }

    public func isWaiting(now: Date = Date()) -> Bool { (waitUntil ?? .distantPast) > now }

    /// The wait is over and nobody has said what happened.
    public func isBack(now: Date = Date()) -> Bool { (waitUntil ?? .distantFuture) <= now }

    /// Due later, but with a step for every working day that is left.
    public func isPressing(now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let due = dueStart(calendar: calendar), openSteps > 0, due >= TaskOrder.startOfTomorrow(now, calendar: calendar) else { return false }
        return openSteps >= TaskOrder.workingDays(from: now, to: due, calendar: calendar)
    }

    public func isStale(now: Date, after days: Int = TaskOrder.staleDays) -> Bool {
        now.timeIntervalSince(touchedAt) >= Double(days) * 86_400
    }
}

/// Decides what is worth seeing first.
///
/// 1. Anything overdue, due today, back from waiting, or too big for the days it has left. Soonest first.
/// 2. One forgotten task. Each gets a turn of a few days, so one ignored task cannot hide the others.
/// 3. Everything else, in the user's own order.
///
/// Tasks that wait for someone are left out until their day comes.
public enum TaskOrder {
    public static let staleDays = 7
    public static let turnDays = 3

    public static func arrange(_ tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) -> [TaskItem] {
        let open = tasks.filter { $0.doneAt == nil && !$0.isWaiting(now: now) }
        let urgent = open.filter { isUrgent($0, now: now, calendar: calendar) }.sorted { day($0, calendar: calendar) < day($1, calendar: calendar) }
        let first = urgent + (forgotten(tasks, now: now, calendar: calendar).map { [$0] } ?? [])
        let taken = Set(first.map(\.id))
        return first + open.filter { !taken.contains($0.id) }
    }

    public static func waiting(_ tasks: [TaskItem], now: Date = Date()) -> [TaskItem] {
        tasks.filter { $0.doneAt == nil && $0.isWaiting(now: now) }.sorted { $0.waitUntil! < $1.waitUntil! }
    }

    /// The forgotten task whose turn it is.
    public static func forgotten(_ tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) -> TaskItem? {
        let stale = tasks.filter { $0.doneAt == nil && !$0.isWaiting(now: now) && $0.isStale(now: now) && !isUrgent($0, now: now, calendar: calendar) }
        if let holder = stale.filter({ $0.hasTurn(now: now) }).max(by: { $0.turnAt! < $1.turnAt! }) { return holder }
        return stale.min { ($0.turnAt ?? .distantPast, $0.touchedAt) < ($1.turnAt ?? .distantPast, $1.touchedAt) }
    }

    static func isUrgent(_ task: TaskItem, now: Date, calendar: Calendar) -> Bool {
        (task.dueStart(calendar: calendar) ?? .distantFuture) < startOfTomorrow(now, calendar: calendar)
            || task.isBack(now: now) || task.isPressing(now: now, calendar: calendar)
    }

    /// A calendar day, not 24 hours: the day a clock change happens is 23 or 25 hours long.
    static func startOfTomorrow(_ now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: 1, to: today) ?? today.addingTimeInterval(86_400)
    }

    private static func day(_ task: TaskItem, calendar: Calendar) -> Date {
        min(task.dueStart(calendar: calendar) ?? .distantFuture, task.waitUntil ?? .distantFuture)
    }

    /// Done tasks stay for this many days. The day-close summary only needs today's.
    public static let keepDoneDays = 30
    /// Undo steps kept in memory.
    public static let historyLimit = 20

    /// Drops tasks that were finished more than `keepDoneDays` days ago. Open tasks are never dropped.
    public static func pruned(_ tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) -> [TaskItem] {
        guard let cutoff = calendar.date(byAdding: .day, value: -keepDoneDays, to: now) else { return tasks }
        return tasks.filter { ($0.doneAt ?? .distantFuture) >= cutoff }
    }

    /// Working days from today up to and including `end`, never less than one.
    public static func workingDays(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: start), count = 0
        while day <= end, count < 60 {
            if !calendar.isDateInWeekend(day) { count += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return max(1, count)
    }

    public static func addWorkingDays(_ count: Int, to start: Date, calendar: Calendar = .current) -> Date {
        var day = calendar.startOfDay(for: start), left = count
        while left > 0, let next = calendar.date(byAdding: .day, value: 1, to: day) {
            day = next
            if !calendar.isDateInWeekend(day) { left -= 1 }
        }
        return day
    }
}

extension TaskItem {
    public func hasTurn(now: Date) -> Bool { turnAt.map { now.timeIntervalSince($0) < Double(TaskOrder.turnDays) * 86_400 } ?? false }
}
