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

    public init(id: UUID = UUID(), title: String, steps: [Step] = [], due: Date? = nil,
                createdAt: Date = Date(), touchedAt: Date? = nil, doneAt: Date? = nil, focusSeconds: Double = 0) {
        self.id = id; self.title = title; self.steps = steps; self.due = due
        self.createdAt = createdAt; self.touchedAt = touchedAt ?? createdAt
        self.doneAt = doneAt; self.focusSeconds = focusSeconds
    }

    public var progress: Double {
        steps.isEmpty ? 0 : Double(steps.filter(\.done).count) / Double(steps.count)
    }

    public func isStale(now: Date, after days: Int = TaskOrder.staleDays) -> Bool {
        now.timeIntervalSince(touchedAt) >= Double(days) * 86_400
    }
}

/// Decides what is worth seeing first.
///
/// 1. Anything overdue or due today, soonest first.
/// 2. One forgotten task: the one left untouched the longest.
/// 3. Everything else, in the user's own order.
public enum TaskOrder {
    public static let staleDays = 7

    public static func arrange(_ tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) -> [TaskItem] {
        let open = tasks.filter { $0.doneAt == nil }
        let endOfToday = calendar.startOfDay(for: now).addingTimeInterval(86_400)
        let urgent = open.filter { ($0.due ?? .distantFuture) < endOfToday }.sorted { $0.due! < $1.due! }
        var rest = open.filter { ($0.due ?? .distantFuture) >= endOfToday }
        var forgotten: [TaskItem] = []
        if let oldest = rest.filter({ $0.isStale(now: now) }).min(by: { $0.touchedAt < $1.touchedAt }) {
            forgotten = [oldest]
            rest.removeAll { $0.id == oldest.id }
        }
        return urgent + forgotten + rest
    }
}
