import Foundation

/// Turns one line of text into a task.
///
///     Studio website: logo, brand kit, landing page friday
///     └ title          └ steps                      └ due
///
///     waiting Ada: logo feedback friday
///             └ who └ title         └ comes back
public struct QuickAdd: Equatable {
    public var title: String
    public var steps: [String]
    public var due: Date?
    public var waitingOn: String?
    public var waitUntil: Date?

    public static func parse(_ input: String, now: Date = Date(), calendar: Calendar = .current) -> QuickAdd? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        var due: Date?
        if let hit = trailingDate(in: text, now: now, calendar: calendar) {
            due = hit.date
            text = hit.rest
        }

        if let wait = waiting(in: text) {
            return QuickAdd(title: wait.title, steps: [], due: nil, waitingOn: wait.who, waitUntil: due ?? TaskOrder.addWorkingDays(3, to: now, calendar: calendar))
        }

        var title = text
        var steps: [String] = []
        if let separator = text.range(of: ": ") ?? text.range(of: " > ") {
            let head = text[..<separator.lowerBound].trimmingCharacters(in: .whitespaces)
            let tailText = text[separator.upperBound...]
            let tail = tailText.split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            if !head.isEmpty, !tail.isEmpty, !isMailPrefix(head), !isClockSplit(head, tailText) {
                title = head
                steps = tail
            }
        }
        return QuickAdd(title: title, steps: steps, due: due)
    }

    /// "Re: invoice" is a subject line, not a task with a step.
    private static func isMailPrefix(_ head: String) -> Bool {
        ["re", "fwd", "fw", "aw", "wg", "ynt", "ilt"].contains(head.lowercased())
    }

    /// "Call at 10: 30" is a time, not a task with a step.
    private static func isClockSplit(_ head: String, _ tail: Substring) -> Bool {
        (head.last?.isNumber ?? false) && (tail.first?.isNumber ?? false)
    }

    /// "waiting Ada: logo", "waiting for Ada: logo", "bekliyorum Ada: logo". Only with a colon, so "Waiting room" stays a title.
    private static func waiting(in text: String) -> (who: String, title: String)? {
        guard let colon = text.range(of: ": ") else { return nil }
        var words = text[..<colon.lowerBound].split(separator: " ").map(String.init)
        let title = text[colon.upperBound...].trimmingCharacters(in: .whitespaces)
        guard let first = words.first?.lowercased(), ["waiting", "wait", "bekliyorum", "bekle"].contains(first), !title.isEmpty else { return nil }
        words.removeFirst()
        if let next = words.first?.lowercased(), ["for", "on"].contains(next) { words.removeFirst() }
        return (1...3).contains(words.count) ? (words.joined(separator: " "), title) : nil
    }

    // MARK: Dates (English and Turkish)

    private static let weekdays: [String: Int] = [
        "sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4, "thursday": 5, "friday": 6, "saturday": 7,
        "sun": 1, "mon": 2, "tue": 3, "wed": 4, "thu": 5, "fri": 6, "sat": 7,
        "pazar": 1, "pazartesi": 2, "salı": 3, "çarşamba": 4, "perşembe": 5, "cuma": 6, "cumartesi": 7,
    ]
    /// Short forms that are also ordinary English words. They only count after "on" or "by".
    private static let needsConnector: Set<String> = ["sun", "sat", "mon", "wed"]

    private static let units: [String: Int] = [
        "day": 1, "days": 1, "week": 7, "weeks": 7, "month": 30, "months": 30,
        "gün": 1, "hafta": 7, "ay": 30,
    ]

    private static func trailingDate(in text: String, now: Date, calendar: Calendar) -> (date: Date, rest: String)? {
        let words = text.split(separator: " ").map(String.init)
        let lower = words.map { $0.lowercased() }
        let today = calendar.startOfDay(for: now)

        func result(_ days: Int, dropping count: Int) -> (Date, String)? {
            // A date on its own is a title, not a due date.
            guard words.count > count, let date = calendar.date(byAdding: .day, value: days, to: today) else { return nil }
            let rest = words.dropLast(count).joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
            return rest.isEmpty ? nil : (date, rest)
        }

        guard let last = lower.last else { return nil }
        if lower.count > 3 {
            let tail = Array(lower.suffix(3))
            if tail[0] == "in", let n = Int(tail[1]), let unit = units[tail[2]] { return result(n * unit, dropping: 3) }
            if let n = Int(tail[0]), let unit = units[tail[1]], tail[2] == "sonra" { return result(n * unit, dropping: 3) }
        }
        if lower.count > 2 {
            let tail = Array(lower.suffix(2))
            if tail == ["next", "week"] || tail == ["haftaya", "bugün"] { return result(7, dropping: 2) }
        }
        switch last {
        case "today", "bugün": return result(0, dropping: 1)
        case "tomorrow", "yarın": return result(1, dropping: 1)
        case "haftaya": return result(7, dropping: 1)
        default: break
        }
        if let weekday = weekdays[last] {
            // "on friday" and "by friday" lose the connector too. "sat" alone is just a word.
            let connector = lower.count > 1 && ["on", "by"].contains(lower[lower.count - 2])
            if needsConnector.contains(last), !connector { return nil }
            let current = calendar.component(.weekday, from: today)
            let ahead = (weekday - current + 7) % 7
            return result(ahead == 0 ? 7 : ahead, dropping: connector ? 2 : 1)
        }
        return nil
    }
}
