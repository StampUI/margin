import Foundation

/// Turns one line of text into a task.
///
///     Studio website: logo, brand kit, landing page friday
///     └ title          └ steps                      └ due
public struct QuickAdd: Equatable {
    public var title: String
    public var steps: [String]
    public var due: Date?

    public static func parse(_ input: String, now: Date = Date(), calendar: Calendar = .current) -> QuickAdd? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        var due: Date?
        if let hit = trailingDate(in: text, now: now, calendar: calendar) {
            due = hit.date
            text = hit.rest
        }

        var title = text
        var steps: [String] = []
        if let separator = text.range(of: ": ") ?? text.range(of: " > ") {
            let head = text[..<separator.lowerBound].trimmingCharacters(in: .whitespaces)
            let tail = text[separator.upperBound...].split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            if !head.isEmpty, !tail.isEmpty {
                title = head
                steps = tail
            }
        }
        return QuickAdd(title: title, steps: steps, due: due)
    }

    // MARK: Dates (English and Turkish)

    private static let weekdays: [String: Int] = [
        "sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4, "thursday": 5, "friday": 6, "saturday": 7,
        "sun": 1, "mon": 2, "tue": 3, "wed": 4, "thu": 5, "fri": 6, "sat": 7,
        "pazar": 1, "pazartesi": 2, "salı": 3, "çarşamba": 4, "perşembe": 5, "cuma": 6, "cumartesi": 7,
    ]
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
            let current = calendar.component(.weekday, from: today)
            let ahead = (weekday - current + 7) % 7
            return result(ahead == 0 ? 7 : ahead, dropping: 1)
        }
        return nil
    }
}
