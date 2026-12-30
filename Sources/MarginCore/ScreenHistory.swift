import Foundation

/// The week before Margin was installed, from macOS's own power log (`pmset -g log`): when the display was on.
/// Needs no permission. It says nothing about which app was in front.
public enum ScreenHistory {
    public static func grid(from log: String, now: Date = Date(), calendar: Calendar = .current) -> WeekGrid {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        var grid = WeekGrid(), on: Date?
        func close(_ end: Date) {
            guard var start = on else { return }
            on = nil
            while start < end {
                let next = min(end, calendar.dateInterval(of: .hour, for: start)?.end ?? end)
                grid.add(next.timeIntervalSince(start), at: start, now: now, calendar: calendar)
                start = next
            }
        }
        for line in log.split(separator: "\n") where line.contains("Display is turned o") {
            guard let date = format.date(from: String(line.prefix(25))) else { continue }
            if line.contains("turned on") { if on == nil { on = date } } else { close(date) }
        }
        close(now)
        return grid
    }
}

extension ActivityLog {
    /// The first hour Margin itself counted.
    func firstHour(calendar: Calendar) -> Date? {
        guard let day = days.keys.min(), let hour = days[day]?.keys.min() else { return nil }
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: hour))
    }

    /// True once a full week was counted by Margin and older history is no longer needed.
    public func coversWeek(now: Date = Date(), calendar: Calendar = .current) -> Bool {
        firstHour(calendar: calendar).map { now.timeIntervalSince($0) > 7 * 86_400 } ?? false
    }

    /// Margin's own count, with screen history filling the hours before it began.
    public func grid(filling history: WeekGrid, now: Date = Date(), calendar: Calendar = .current) -> WeekGrid {
        var grid = grid(now: now, calendar: calendar)
        let first = firstHour(calendar: calendar) ?? now
        for row in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: row - 6, to: calendar.startOfDay(for: now)) else { continue }
            for hour in 0..<24 where day.addingTimeInterval(Double(hour) * 3_600) <= first {
                grid.cells[row][hour] = max(grid.cells[row][hour], history.cells[row][hour])
            }
        }
        return grid
    }
}
