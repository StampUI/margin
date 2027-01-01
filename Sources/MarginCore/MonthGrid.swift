import Foundation

/// The weeks a month touches, as rows of seven days, starting on the user's first day of the week.
public struct MonthGrid: Equatable, Sendable {
    /// Start of the first day of the month.
    public let month: Date
    public let weeks: [[Date]]

    public init(containing date: Date, calendar: Calendar = .current) {
        let month = calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
        let lead = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        let days = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        self.month = month
        weeks = (0..<(lead + days + 6) / 7).map { week in
            // Noon first: some zones have no midnight on the day their clocks change.
            (0..<7).compactMap { day in Self.day(month, offset: week * 7 + day - lead, calendar: calendar) }
        }
    }

    public var first: Date { weeks[0][0] }
    public var last: Date { weeks[weeks.count - 1][6] }

    public func contains(_ date: Date, calendar: Calendar = .current) -> Bool { calendar.isDate(date, equalTo: month, toGranularity: .month) }

    /// The first day of the month `offset` months away.
    public static func month(_ date: Date, offset: Int, calendar: Calendar = .current) -> Date {
        let start = calendar.dateInterval(of: .month, for: date)?.start ?? date
        return calendar.date(byAdding: .month, value: offset, to: start) ?? start
    }

    /// Every day something from `start` to `end` is on, as starts of days. Ending at midnight does not reach into the next day.
    public static func days(from start: Date, to end: Date, within range: ClosedRange<Date>, calendar: Calendar = .current) -> [Date] {
        let firstDay = calendar.startOfDay(for: start)
        let lastDay = end > start ? calendar.startOfDay(for: end.addingTimeInterval(-1)) : firstDay
        var day = max(firstDay, calendar.startOfDay(for: range.lowerBound)), found: [Date] = []
        while day <= lastDay, day <= range.upperBound {
            found.append(day)
            guard let next = Self.day(day, offset: 1, calendar: calendar), next > day else { break }
            day = next
        }
        return found
    }

    private static func day(_ date: Date, offset: Int, calendar: Calendar) -> Date? {
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        return calendar.date(byAdding: .day, value: offset, to: noon).map { calendar.startOfDay(for: $0) }
    }
}
