import XCTest
@testable import MarginCore

/// Shared fixtures: a fixed Thursday in UTC, so dates in every test read the same anywhere.
class MarginTestCase: XCTestCase {
    var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c
    }()
    // Thursday
    let now = ISO8601DateFormatter().date(from: "2026-12-31T10:00:00Z")!
    func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))! }
    func add(_ text: String) -> QuickAdd? { QuickAdd.parse(text, now: now, calendar: calendar) }
}
