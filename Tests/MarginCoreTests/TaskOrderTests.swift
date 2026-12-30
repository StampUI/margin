import XCTest
@testable import MarginCore

final class TaskOrderTests: MarginTestCase {
    func testOrderLiftsUrgentThenOneForgotten() {
        let tasks = [
            TaskItem(title: "fresh", createdAt: day(-1)),
            TaskItem(title: "old", createdAt: day(-10)),
            TaskItem(title: "oldest", createdAt: day(-30)),
            TaskItem(title: "late", due: day(-1), createdAt: day(-3)),
            TaskItem(title: "today", due: day(0), createdAt: day(-3)),
            TaskItem(title: "done", createdAt: day(-90), doneAt: now),
        ]
        XCTAssertEqual(TaskOrder.arrange(tasks, now: now, calendar: calendar).map(\.title), ["late", "today", "oldest", "fresh", "old"])
    }

    func testBigTaskRisesBeforeItsDueDate() {
        // Thursday. Due next Wednesday leaves Thu, Fri, Mon, Tue, Wed: five working days.
        XCTAssertEqual(TaskOrder.workingDays(from: now, to: day(6), calendar: calendar), 5)
        func site(_ steps: Int) -> TaskItem { TaskItem(title: "site", steps: (0..<steps).map { Step(title: "\($0)") }, due: day(6), createdAt: day(-1)) }
        XCTAssertFalse(site(4).isPressing(now: now, calendar: calendar))
        XCTAssertTrue(site(5).isPressing(now: now, calendar: calendar))
        XCTAssertFalse(TaskItem(title: "no steps", due: day(1), createdAt: day(-1)).isPressing(now: now, calendar: calendar))
        let other = TaskItem(title: "other", createdAt: day(-1))
        XCTAssertEqual(TaskOrder.arrange([other, site(5)], now: now, calendar: calendar).map(\.title), ["site", "other"])
        XCTAssertEqual(TaskOrder.arrange([other, site(4)], now: now, calendar: calendar).map(\.title), ["other", "site"])
    }

    func testForgottenTasksTakeTurns() {
        var tasks = [TaskItem(title: "a", createdAt: day(-30)), TaskItem(title: "b", createdAt: day(-20)), TaskItem(title: "c", createdAt: day(-10))]
        var seen: [String] = []
        for offset in 0..<12 {
            let today = day(offset)
            guard let turn = TaskOrder.forgotten(tasks, now: today, calendar: calendar) else { return XCTFail() }
            if !turn.hasTurn(now: today) { tasks[tasks.firstIndex { $0.id == turn.id }!].turnAt = today }
            seen.append(turn.title)
        }
        XCTAssertEqual(seen.joined(), "aaabbbcccaaa")
    }

    func testWaiting() {
        let parsed = add("waiting Ada: logo feedback friday")
        XCTAssertEqual(parsed, QuickAdd(title: "logo feedback", steps: [], due: nil, waitingOn: "Ada", waitUntil: day(1)))
        XCTAssertEqual(add("Waiting for Ada Lovelace: logo")?.waitingOn, "Ada Lovelace")
        XCTAssertEqual(add("Waiting for Ada: logo")?.waitUntil, day(5), "three working days after a Thursday is Tuesday")
        XCTAssertEqual(add("bekliyorum Ada: logo yarın")?.waitUntil, day(1))
        XCTAssertNil(add("Waiting room sofa")?.waitingOn)
        let task = TaskItem(parsed!, now: now), other = TaskItem(title: "other", createdAt: now)
        XCTAssertEqual(TaskOrder.arrange([other, task], now: now, calendar: calendar).map(\.title), ["other"])
        XCTAssertEqual(TaskOrder.waiting([other, task], now: now).map(\.title), ["logo feedback"])
        XCTAssertEqual(TaskOrder.arrange([other, task], now: day(1), calendar: calendar).map(\.title), ["logo feedback", "other"])
    }

    func testOldTaskFilesStillLoad() throws {
        let old = #"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"x","steps":[],"createdAt":1,"touchedAt":1,"focusSeconds":0}]"#
        XCTAssertEqual(try JSONDecoder().decode([TaskItem].self, from: Data(old.utf8)).first?.title, "x")
    }
}
