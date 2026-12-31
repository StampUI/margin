import XCTest
@testable import MarginCore

final class RemindersTests: MarginTestCase {
    /// Runs one round of sync against a pretend Reminders list.
    private func sync(_ tasks: inout [TaskItem], _ list: inout [ReminderSync.Remote], _ state: inout ReminderSync.State) {
        let plan = ReminderSync.plan(tasks: tasks, remote: list, state: state, now: now, calendar: calendar)
        tasks = plan.tasks; state = plan.state
        list.removeAll { plan.remove.contains($0.id) }
        for item in plan.update { list[list.firstIndex { $0.id == item.id }!] = item }
        for task in plan.create {
            let id = "r\(UUID())"
            list.append(.init(id: id, title: task.title, due: task.due, done: false)); state.link(id, to: task)
        }
        // A second round right after must find nothing to do.
        let again = ReminderSync.plan(tasks: tasks, remote: list, state: state, now: now, calendar: calendar)
        XCTAssertEqual(again, .init(tasks: tasks, state: state))
    }

    func testRemindersBothWays() {
        var tasks = [TaskItem(title: "Mac task", createdAt: day(-1))], list: [ReminderSync.Remote] = [], state = ReminderSync.State()
        sync(&tasks, &list, &state)
        XCTAssertEqual(list.map(\.title), ["Mac task"])

        list.append(.init(id: "phone", title: "Northwind: logo, landing friday", due: nil, done: false))
        sync(&tasks, &list, &state)
        XCTAssertEqual(tasks.first?.title, "Northwind"); XCTAssertEqual(tasks.first?.steps.map(\.title), ["logo", "landing"])
        XCTAssertEqual(list.last, .init(id: "phone", title: "Northwind", due: day(1), done: false))

        list[0].done = true; tasks[0].title = "Northwind site"
        sync(&tasks, &list, &state)
        XCTAssertNotNil(tasks[1].doneAt); XCTAssertEqual(list[1].title, "Northwind site")

        tasks.removeAll { $0.title == "Northwind site" }
        sync(&tasks, &list, &state)
        XCTAssertEqual(list.map(\.title), ["Mac task"])
    }

    func testRemindersNeverLoseATask() {
        var tasks = [TaskItem(title: "a", createdAt: now), TaskItem(title: "b", createdAt: now)], list: [ReminderSync.Remote] = [], state = ReminderSync.State()
        sync(&tasks, &list, &state)
        // iCloud has not loaded yet: nothing is dropped or sent twice.
        let empty = ReminderSync.plan(tasks: tasks, remote: [], state: state, now: now, calendar: calendar)
        XCTAssertEqual(empty, .init(tasks: tasks, state: state))
        // New identifiers after a full sync.
        list = list.map { .init(id: "new" + $0.id, title: $0.title, due: $0.due, done: $0.done) }
        sync(&tasks, &list, &state)
        XCTAssertEqual(tasks.count, 2); XCTAssertEqual(list.count, 2)
        // Deleted on the phone: stays on the Mac, is not sent back.
        list.removeAll { $0.title == "a" }
        sync(&tasks, &list, &state)
        XCTAssertEqual(tasks.map(\.title), ["a", "b"]); XCTAssertEqual(list.map(\.title), ["b"])
        // A lost task file must not wipe the phone.
        list.append(.init(id: "c", title: "c", due: nil, done: false)); sync(&tasks, &list, &state)
        XCTAssertEqual(ReminderSync.plan(tasks: [], remote: list, state: state, now: now, calendar: calendar).remove, [])
    }

    func testLostTaskFileNeverDeletesRemindersAndPullsThemBack() {
        var tasks = [TaskItem(title: "only", createdAt: now)], list: [ReminderSync.Remote] = [], state = ReminderSync.State()
        sync(&tasks, &list, &state)
        XCTAssertEqual(state.links.count, 1)
        // The task file is gone: one link, no tasks.
        let one = ReminderSync.plan(tasks: [], remote: list, state: state, now: now, calendar: calendar)
        XCTAssertEqual(one.remove, [])
        XCTAssertEqual(one.tasks.map(\.title), ["only"], "comes back from Reminders")
        XCTAssertNil(one.update.first)

        // Several links, and one new task typed since the file was lost.
        tasks = [TaskItem(title: "a", createdAt: now), TaskItem(title: "b", createdAt: now)]; list = []; state = .init()
        sync(&tasks, &list, &state)
        let many = ReminderSync.plan(tasks: [TaskItem(title: "fresh", createdAt: now)], remote: list, state: state, now: now, calendar: calendar)
        XCTAssertEqual(many.remove, [])
        XCTAssertEqual(Set(many.tasks.map(\.title)), ["fresh", "a", "b"])
    }

    func testDeletingTheLastTaskOfSeveralStillWorksWhenOthersRemain() {
        var tasks = [TaskItem(title: "a", createdAt: now), TaskItem(title: "b", createdAt: now)], list: [ReminderSync.Remote] = [], state = ReminderSync.State()
        sync(&tasks, &list, &state)
        tasks.removeAll { $0.title == "a" }
        sync(&tasks, &list, &state)
        XCTAssertEqual(list.map(\.title), ["b"])
    }
}
