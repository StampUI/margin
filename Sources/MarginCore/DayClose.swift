import Foundation

/// How the day's sentence reads, and when it turns into the day's result.
public enum DayClose {
    /// A piece of the sentence: quiet words, or a fact with its icon.
    public enum Part: Equatable, Sendable {
        case words(String)
        case fact(symbol: String, text: String)
    }

    public struct Facts: Equatable, Sendable {
        public var closed: Int
        public var focus: TimeInterval
        public var steps: Int
        public init(closed: Int = 0, focus: TimeInterval = 0, steps: Int = 0) { self.closed = closed; self.focus = focus; self.steps = steps }
    }

    public static let startHour = 17

    /// From five in the afternoon, once no meeting is left.
    public static func isClosing(now: Date, meetingsLeft: Int, calendar: Calendar = .current) -> Bool {
        meetingsLeft == 0 && calendar.component(.hour, from: now) >= startHour
    }

    /// "Hello" after midnight: "Good evening" at three in the morning reads wrong.
    public static func greeting(now: Date, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: now) {
        case 5..<12: "Good morning"
        case 12..<18: "Good afternoon"
        case 18..<24: "Good evening"
        default: "Hello"
        }
    }

    public static func counted(_ count: Int, _ word: String) -> String { "\(count)\u{00A0}\(word)\(count == 1 ? "" : "s")" }

    /// "45 min", "1 h", "1 h 20 min".
    public static func focusText(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60), hours = minutes / 60, rest = minutes % 60
        if hours == 0 { return "\(minutes)\u{00A0}min" }
        return rest == 0 ? "\(hours)\u{00A0}h" : "\(hours)\u{00A0}h \(rest)\u{00A0}min"
    }

    /// The day's result, after the greeting. Only facts above zero; `nil` when nothing happened.
    public static func result(_ facts: Facts) -> [Part]? {
        let focused = facts.focus >= 60
        var parts: [Part] = []
        switch (facts.closed > 0, focused) {
        case (true, true):
            parts = [.words("You closed "), .fact(symbol: "checkmark.square", text: counted(facts.closed, "task")),
                     .words(" and focused "), .fact(symbol: "timer", text: focusText(facts.focus)), .words(".")]
        case (true, false): parts = [.words("You closed "), .fact(symbol: "checkmark.square", text: counted(facts.closed, "task")), .words(".")]
        case (false, true): parts = [.words("You focused "), .fact(symbol: "timer", text: focusText(facts.focus)), .words(".")]
        case (false, false): break
        }
        if facts.steps > 0 {
            parts += [.words(parts.isEmpty ? "Agents took " : " Agents took "), .fact(symbol: "sparkle", text: counted(facts.steps, "step")), .words(".")]
        }
        return parts.isEmpty ? nil : parts
    }

    /// Open tasks due today or earlier: the ones "today" counts, and the ones "Move to tomorrow" moves.
    public static func dueByToday(_ open: [TaskItem], now: Date, calendar: Calendar = .current) -> [TaskItem] {
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return [] }
        return open.filter { $0.doneAt == nil && ($0.dueStart(calendar: calendar).map { $0 < tomorrow } ?? false) }
    }

    public static func closedToday(_ tasks: [TaskItem], now: Date, calendar: Calendar = .current) -> Int {
        tasks.filter { $0.doneAt.map { calendar.isDate($0, inSameDayAs: now) } ?? false }.count
    }

    public static func moveLabel(_ count: Int) -> String { "Move \(count) to tomorrow" }

    /// The usual sentence after the greeting: meetings left and tasks. "Today" counts only what is due by today.
    public static func plan(meetings: Int, open: Int, due: Int, calendarOff: Bool) -> [Part] {
        let meetingFact = Part.fact(symbol: "calendar", text: counted(meetings, "meeting"))
        let dueFact = Part.fact(symbol: "checkmark.square", text: counted(due, "task"))
        let openFact = Part.fact(symbol: "checkmark.square", text: counted(open, "task"))
        switch (meetings, open) {
        case (0, 0): return [.words("Nothing is waiting for you.")]
        case (0, _):
            if due > 0 { return [.words("You have "), dueFact, .words(calendarOff ? " today." : " today and no meetings left.")] }
            return [.words("You have "), openFact, .words(calendarOff ? " open." : " open and no meetings left today.")]
        case (_, 0): return [.words("You have "), meetingFact, .words(" left today.")]
        default:
            if due > 0 { return [.words("You have "), meetingFact, .words(" and "), dueFact, .words(" today.")] }
            return [.words("You have "), meetingFact, .words(" left today and "), openFact, .words(" open.")]
        }
    }

    // MARK: Focus by day

    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Adds focus time to its day and drops days older than `keep`.
    public static func record(_ seconds: TimeInterval, at date: Date, in days: [String: Double], keep: Int = 14, calendar: Calendar = .current) -> [String: Double] {
        var days = days
        days[dayKey(date, calendar: calendar), default: 0] += seconds
        guard let oldest = calendar.date(byAdding: .day, value: -(keep - 1), to: calendar.startOfDay(for: date)) else { return days }
        let cutoff = dayKey(oldest, calendar: calendar)
        return days.filter { $0.key >= cutoff }
    }
}
