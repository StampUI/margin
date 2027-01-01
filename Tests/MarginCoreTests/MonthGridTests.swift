import XCTest
@testable import MarginCore

final class MonthGridTests: MarginTestCase {
    private func date(_ text: String) -> Date { ISO8601DateFormatter().date(from: text + "T00:00:00Z")! }

    func testStartsOnTheFirstWeekday() {
        calendar.firstWeekday = 2
        let monday = MonthGrid(containing: date("2027-01-15"), calendar: calendar)
        XCTAssertEqual(monday.first, date("2026-12-28"))
        XCTAssertEqual(monday.last, date("2027-01-31"))
        XCTAssertEqual(monday.weeks.count, 5)
        calendar.firstWeekday = 1
        let sunday = MonthGrid(containing: date("2027-01-15"), calendar: calendar)
        XCTAssertEqual(sunday.first, date("2026-12-27"))
        XCTAssertEqual(sunday.last, date("2027-02-06"))
        XCTAssertEqual(sunday.weeks.count, 6)
    }

    func testFourWeekFebruary() {
        calendar.firstWeekday = 2
        let grid = MonthGrid(containing: date("2027-02-10"), calendar: calendar)
        XCTAssertEqual(grid.weeks.count, 4)
        XCTAssertEqual(grid.first, date("2027-02-01"))
        XCTAssertEqual(grid.last, date("2027-02-28"))
        XCTAssertTrue(grid.contains(date("2027-02-28"), calendar: calendar))
        XCTAssertFalse(grid.contains(date("2027-03-01"), calendar: calendar))
    }

    func testEveryDayOnceWhenClocksChange() {
        // Beirut and Santiago have days that start at 01:00.
        for zone in ["Europe/Istanbul", "America/New_York", "Asia/Beirut", "America/Santiago", "Pacific/Apia"] {
            calendar.timeZone = TimeZone(identifier: zone)!
            for month in 0..<24 {
                let grid = MonthGrid(containing: MonthGrid.month(now, offset: month, calendar: calendar), calendar: calendar)
                let days = grid.weeks.flatMap { $0 }
                XCTAssertTrue(grid.weeks.allSatisfy { $0.count == 7 }, zone)
                XCTAssertEqual(Set(days).count, days.count, zone)
                XCTAssertTrue(days.allSatisfy { calendar.startOfDay(for: $0) == $0 }, zone)
                XCTAssertEqual(days.filter { grid.contains($0, calendar: calendar) }.count, calendar.range(of: .day, in: .month, for: grid.month)!.count, zone)
            }
        }
    }

    func testMonthOffsetCrossesTheYear() {
        XCTAssertEqual(MonthGrid.month(now, offset: 1, calendar: calendar), date("2027-01-01"))
        XCTAssertEqual(MonthGrid.month(now, offset: -12, calendar: calendar), date("2025-12-01"))
    }

    func testDaysOfAnEvent() {
        let range = date("2026-12-28")...date("2027-01-31")
        func days(_ start: Date, _ end: Date) -> [Date] { MonthGrid.days(from: start, to: end, within: range, calendar: calendar) }
        XCTAssertEqual(days(now, now.addingTimeInterval(3_600)), [day(0)])
        XCTAssertEqual(days(now, now), [day(0)], "no length")
        XCTAssertEqual(days(now, day(1)), [day(0)], "midnight does not reach into the next day")
        XCTAssertEqual(days(now, day(2).addingTimeInterval(60)), [day(0), day(1), day(2)])
        XCTAssertEqual(days(date("2026-12-01"), date("2026-12-30")), [date("2026-12-28"), date("2026-12-29")], "cut at the grid")
        XCTAssertEqual(days(date("2027-01-31"), date("2027-03-01")), [date("2027-01-31")])
        XCTAssertEqual(days(date("2026-12-01"), date("2026-12-02")), [])
    }
}
