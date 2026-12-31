import XCTest
@testable import MarginCore

final class TaskDayTests: MarginTestCase {
    private func zone(_ id: String) -> Calendar {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: id)!; return c
    }

    func testFinishedTasksGoAfterThirtyDays() {
        let tasks = [
            TaskItem(title: "open and old", createdAt: day(-400)),
            TaskItem(title: "done today", createdAt: day(-5), doneAt: now),
            TaskItem(title: "done 29 days ago", createdAt: day(-40), doneAt: day(-29)),
            TaskItem(title: "done 31 days ago", createdAt: day(-60), doneAt: day(-31)),
            TaskItem(title: "done long ago", createdAt: day(-300), doneAt: day(-200)),
        ]
        XCTAssertEqual(TaskOrder.pruned(tasks, now: now, calendar: calendar).map(\.title), ["open and old", "done today", "done 29 days ago"])
        XCTAssertEqual(TaskOrder.historyLimit, 20)
    }

    func testDueTodayIsNotLateUntilTheDayEnds() {
        let berlin = zone("Europe/Berlin")
        let due = berlin.startOfDay(for: berlin.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 12))!)
        let task = TaskItem(title: "t", due: due, createdAt: due)
        let evening = berlin.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 23, minute: 59))!
        let morning = berlin.date(from: DateComponents(year: 2026, month: 6, day: 11, hour: 0, minute: 1))!
        XCTAssertFalse(task.isLate(now: due, calendar: berlin))
        XCTAssertFalse(task.isLate(now: evening, calendar: berlin))
        XCTAssertTrue(task.isLate(now: morning, calendar: berlin))
        XCTAssertFalse(TaskItem(title: "none", createdAt: due).isLate(now: morning, calendar: berlin))
    }

    func testDueDayKeepsItsCalendarDayInAnotherTimeZone() {
        let berlin = zone("Europe/Berlin"), newYork = zone("America/New_York")
        let due = berlin.date(from: DateComponents(year: 2026, month: 6, day: 10))!   // 10 June, 00:00 in Berlin = 9 June, 18:00 in New York
        let task = TaskItem(title: "t", due: due, dueZone: "Europe/Berlin", createdAt: due)
        let start = task.dueStart(calendar: newYork)
        XCTAssertEqual(start, newYork.date(from: DateComponents(year: 2026, month: 6, day: 10)))
        XCTAssertEqual(task.dueStart(calendar: berlin), due)
        let noon = newYork.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 12))!
        XCTAssertFalse(task.isLate(now: noon, calendar: newYork), "still due today after the move")
        XCTAssertTrue(task.isLate(now: newYork.date(from: DateComponents(year: 2026, month: 6, day: 11, hour: 1))!, calendar: newYork))
        // Tasks without a stored zone are read as they always were.
        XCTAssertEqual(TaskItem(title: "old", due: due, createdAt: due).dueStart(calendar: newYork), due)
    }

    func testDueSetFromQuickAddRemembersItsZone() {
        let berlin = zone("Europe/Berlin")
        let task = TaskItem(QuickAdd.parse("Pay rent tomorrow", now: now, calendar: berlin)!, now: now, calendar: berlin)
        XCTAssertEqual(task.dueZone, "Europe/Berlin")
        XCTAssertEqual(TaskItem(QuickAdd.parse("Pay rent", now: now, calendar: berlin)!, now: now, calendar: berlin).dueZone, nil)
        var edited = task
        edited.due = nil
        XCTAssertNil(edited.dueZone)
    }
}
