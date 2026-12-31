import XCTest
@testable import MarginCore

final class DayCloseTests: MarginTestCase {
    private func hour(_ h: Int, _ m: Int = 0) -> Date { day(0).addingTimeInterval(Double(h * 3_600 + m * 60)) }
    private func text(_ parts: [DayClose.Part]?) -> String? {
        parts?.map { if case .words(let w) = $0 { w } else if case .fact(_, let t) = $0 { "[\(t)]" } else { "" } }.joined()
            .replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    func testWhenTheDayCloses() {
        XCTAssertFalse(DayClose.isClosing(now: hour(16, 59), meetingsLeft: 0, calendar: calendar))
        XCTAssertTrue(DayClose.isClosing(now: hour(17), meetingsLeft: 0, calendar: calendar))
        XCTAssertFalse(DayClose.isClosing(now: hour(18, 30), meetingsLeft: 1, calendar: calendar), "a meeting is still to come")
        XCTAssertTrue(DayClose.isClosing(now: hour(23, 59), meetingsLeft: 0, calendar: calendar))
        XCTAssertFalse(DayClose.isClosing(now: hour(2), meetingsLeft: 0, calendar: calendar), "after midnight is a new day")
    }

    func testGreeting() {
        XCTAssertEqual(DayClose.greeting(now: hour(0, 30), calendar: calendar), "Hello")
        XCTAssertEqual(DayClose.greeting(now: hour(4, 59), calendar: calendar), "Hello")
        XCTAssertEqual(DayClose.greeting(now: hour(5), calendar: calendar), "Good morning")
        XCTAssertEqual(DayClose.greeting(now: hour(12), calendar: calendar), "Good afternoon")
        XCTAssertEqual(DayClose.greeting(now: hour(17, 59), calendar: calendar), "Good afternoon")
        XCTAssertEqual(DayClose.greeting(now: hour(18), calendar: calendar), "Good evening")
        XCTAssertEqual(DayClose.greeting(now: hour(23, 59), calendar: calendar), "Good evening")
    }

    func testResult() {
        XCTAssertNil(DayClose.result(.init()), "nothing happened: the usual sentence stays")
        XCTAssertNil(DayClose.result(.init(focus: 59)), "under a minute of focus is nothing")
        XCTAssertEqual(text(DayClose.result(.init(closed: 4, focus: 4_800, steps: 312))),
                       "You closed [4 tasks] and focused [1 h 20 min]. Agents took [312 steps].")
        XCTAssertEqual(text(DayClose.result(.init(closed: 1))), "You closed [1 task].")
        XCTAssertEqual(text(DayClose.result(.init(focus: 2_700))), "You focused [45 min].")
        XCTAssertEqual(text(DayClose.result(.init(steps: 1))), "Agents took [1 step].")
        XCTAssertEqual(text(DayClose.result(.init(focus: 7_200, steps: 9))), "You focused [2 h]. Agents took [9 steps].")
    }

    func testCounts() {
        let done = TaskItem(title: "a", createdAt: day(-2), doneAt: hour(9))
        let doneYesterday = TaskItem(title: "b", createdAt: day(-2), doneAt: day(-1).addingTimeInterval(3_600))
        let today = TaskItem(title: "c", due: day(0), createdAt: day(-2))
        let late = TaskItem(title: "d", due: day(-3), createdAt: day(-4))
        let later = TaskItem(title: "e", due: day(2), createdAt: day(-1))
        let someday = TaskItem(title: "f", createdAt: day(-1))
        let all = [done, doneYesterday, today, late, later, someday]
        XCTAssertEqual(DayClose.closedToday(all, now: now, calendar: calendar), 1)
        XCTAssertEqual(DayClose.dueByToday(all, now: now, calendar: calendar).map(\.title), ["c", "d"])
        XCTAssertEqual(DayClose.moveLabel(2), "Move 2 to tomorrow")
    }

    func testPlan() {
        XCTAssertEqual(text(DayClose.plan(meetings: 0, open: 0, due: 0, calendarOff: false)), "Nothing is waiting for you.")
        XCTAssertEqual(text(DayClose.plan(meetings: 0, open: 5, due: 0, calendarOff: false)), "You have [5 tasks] open and no meetings left today.")
        XCTAssertEqual(text(DayClose.plan(meetings: 0, open: 5, due: 2, calendarOff: false)), "You have [2 tasks] today and no meetings left.")
        XCTAssertEqual(text(DayClose.plan(meetings: 2, open: 5, due: 1, calendarOff: false)), "You have [2 meetings] and [1 task] today.")
        XCTAssertEqual(text(DayClose.plan(meetings: 2, open: 5, due: 0, calendarOff: false)), "You have [2 meetings] left today and [5 tasks] open.")
        XCTAssertEqual(text(DayClose.plan(meetings: 1, open: 0, due: 0, calendarOff: false)), "You have [1 meeting] left today.")
    }

    func testFocusDays() {
        var days: [String: Double] = [:]
        days = DayClose.record(600, at: hour(9), in: days, calendar: calendar)
        days = DayClose.record(900, at: hour(15), in: days, calendar: calendar)
        XCTAssertEqual(days[DayClose.dayKey(now, calendar: calendar)], 1_500)
        XCTAssertEqual(DayClose.dayKey(now, calendar: calendar), "2026-12-31")
        days["2026-12-18"] = 60; days["2026-12-17"] = 60
        days = DayClose.record(60, at: hour(16), in: days, keep: 14, calendar: calendar)
        XCTAssertNotNil(days["2026-12-18"], "fourteen days are kept")
        XCTAssertNil(days["2026-12-17"])
    }
}
