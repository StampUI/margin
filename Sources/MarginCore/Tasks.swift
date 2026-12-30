import Foundation

public struct Step: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var done: Bool

    public init(id: UUID = UUID(), title: String, done: Bool = false) {
        self.id = id; self.title = title; self.done = done
    }
}

public struct TaskItem: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var steps: [Step]
    public var due: Date?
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

    public init(id: UUID = UUID(), title: String, steps: [Step] = [], due: Date? = nil,
                createdAt: Date = Date(), touchedAt: Date? = nil, doneAt: Date? = nil, focusSeconds: Double = 0) {
        self.id = id; self.title = title; self.steps = steps; self.due = due
        self.createdAt = createdAt; self.touchedAt = touchedAt ?? createdAt
        self.doneAt = doneAt; self.focusSeconds = focusSeconds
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
        guard let due, openSteps > 0, due >= calendar.startOfDay(for: now).addingTimeInterval(86_400) else { return false }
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
        let urgent = open.filter { isUrgent($0, now: now, calendar: calendar) }.sorted { day($0) < day($1) }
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
        (task.due ?? .distantFuture) < calendar.startOfDay(for: now).addingTimeInterval(86_400)
            || task.isBack(now: now) || task.isPressing(now: now, calendar: calendar)
    }

    private static func day(_ task: TaskItem) -> Date { min(task.due ?? .distantFuture, task.waitUntil ?? .distantFuture) }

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
