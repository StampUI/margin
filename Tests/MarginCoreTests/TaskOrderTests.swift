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

    // MARK: Clock changes

    private var berlin: Calendar {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Berlin")!; return c
    }
    private func berlinDate(_ text: String) -> Date {
        let f = DateFormatter(); f.calendar = berlin; f.timeZone = berlin.timeZone; f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: text)!
    }

    func testDayThatHas23HoursIsStillOneDay() {
        let cal = berlin
        // Sunday 29 March 2026: the clocks jump forward, the day has 23 hours.
        let sunday = berlinDate("2026-03-29 10:00"), monday = berlinDate("2026-03-30 00:00")
        XCTAssertEqual(cal.dateComponents([.hour], from: cal.startOfDay(for: sunday), to: monday).hour, 23)
        let other = TaskItem(title: "other", createdAt: berlinDate("2026-03-28 10:00"))
        let tomorrow = TaskItem(title: "tomorrow", due: monday, createdAt: berlinDate("2026-03-28 10:00"))
        XCTAssertEqual(TaskOrder.arrange([other, tomorrow], now: sunday, calendar: cal).map(\.title), ["other", "tomorrow"], "due Monday is not due today")
        let today = TaskItem(title: "today", due: cal.startOfDay(for: sunday), createdAt: berlinDate("2026-03-28 10:00"))
        XCTAssertEqual(TaskOrder.arrange([other, today], now: sunday, calendar: cal).map(\.title), ["today", "other"])
        // One open step and one working day left (Monday): the task is pressing.
        let step = TaskItem(title: "step", steps: [Step(title: "x")], due: monday, createdAt: berlinDate("2026-03-28 10:00"))
        XCTAssertTrue(step.isPressing(now: sunday, calendar: cal))
    }

    func testDayThatHas25HoursIsStillOneDay() {
        let cal = berlin
        // Sunday 25 October 2026: the clocks go back, the day has 25 hours.
        let sunday = berlinDate("2026-10-25 23:30"), monday = berlinDate("2026-10-26 00:00")
        XCTAssertEqual(cal.dateComponents([.hour], from: cal.startOfDay(for: sunday), to: monday).hour, 25)
        let other = TaskItem(title: "other", createdAt: berlinDate("2026-10-24 10:00"))
        let tomorrow = TaskItem(title: "tomorrow", due: monday, createdAt: berlinDate("2026-10-24 10:00"))
        XCTAssertEqual(TaskOrder.arrange([other, tomorrow], now: sunday, calendar: cal).map(\.title), ["other", "tomorrow"])
        let step = TaskItem(title: "step", steps: [Step(title: "x")], due: monday, createdAt: berlinDate("2026-10-24 10:00"))
        XCTAssertTrue(step.isPressing(now: sunday, calendar: cal))
        XCTAssertTrue(TaskItem(title: "today", due: cal.startOfDay(for: sunday), createdAt: now).isLate(now: berlinDate("2026-10-26 00:30"), calendar: cal))
    }

    // MARK: Old and odd files

    private func decode(_ json: String) throws -> [TaskItem] { try JSONDecoder().decode([TaskItem].self, from: Data(json.utf8)) }

    func testTasksLoadWithOnlyIdAndTitle() throws {
        let tasks = try decode(#"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"bare"}]"#)
        XCTAssertEqual(tasks.count, 1)
        XCTAssertEqual(tasks[0].title, "bare"); XCTAssertEqual(tasks[0].steps, []); XCTAssertNil(tasks[0].due)
        XCTAssertEqual(tasks[0].focusSeconds, 0); XCTAssertEqual(tasks[0].touchedAt, tasks[0].createdAt)
    }

    func testUnknownAndMissingFieldsDoNotLoseTasks() throws {
        let json = #"""
        [{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"a","createdAt":1,"color":"red","steps":[{"id":"7F9619FF-8B86-D011-B42D-00C04FC964FF","title":"s","note":"new"}]},
         {"id":"8F9619FF-8B86-D011-B42D-00C04FC964FF","title":"b","touchedAt":5,"createdAt":2,"future":{"x":1}}]
        """#
        let tasks = try decode(json)
        XCTAssertEqual(tasks.map(\.title), ["a", "b"])
        XCTAssertEqual(tasks[0].steps.map(\.title), ["s"]); XCTAssertEqual(tasks[0].steps.map(\.done), [false])
        XCTAssertEqual(tasks[1].touchedAt.timeIntervalSinceReferenceDate, 5)
    }

    func testTaskRoundTripKeepsEveryField() throws {
        var task = TaskItem(title: "t", steps: [Step(title: "s", done: true)], due: day(2), createdAt: day(-1), doneAt: day(0), focusSeconds: 30)
        task.waitingOn = "Ada"; task.waitUntil = day(3); task.turnAt = day(-2)
        let back = try decode(String(data: try JSONEncoder().encode([task]), encoding: .utf8)!)
        XCTAssertEqual(back, [task])
    }
}
