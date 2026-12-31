import Foundation

/// Keeps the task list and one Apple Reminders list the same, so tasks can be added and ticked off on a phone.
/// Title, day and done travel both ways. Steps stay in Margin: EventKit has no access to subtasks.
public enum ReminderSync {
    public struct Remote: Equatable, Sendable {
        public var id: String, title: String, due: Date?, done: Bool
        public init(id: String, title: String, due: Date?, done: Bool) { self.id = id; self.title = title; self.due = due; self.done = done }
    }

    /// What both sides agreed on last time. A field that differs from it was changed on that side.
    public struct Link: Codable, Equatable, Sendable { var task: UUID, title: String, due: Date?, done: Bool }

    public struct State: Codable, Equatable, Sendable {
        public var links: [String: Link] = [:]
        /// Deleted on the phone. They stay on the Mac and are not sent again.
        public var kept: Set<UUID> = []
        public init() {}
        public mutating func link(_ id: String, to task: TaskItem) { links[id] = Link(task: task.id, title: task.title, due: task.due, done: task.doneAt != nil) }
    }

    public struct Plan: Equatable {
        public var tasks: [TaskItem]
        public var state: State
        public var create: [TaskItem] = []
        public var update: [Remote] = []
        public var remove: [String] = []
    }

    public static func plan(tasks: [TaskItem], remote: [Remote], state: State, now: Date = Date(), calendar: Calendar = .current) -> Plan {
        var plan = Plan(tasks: tasks, state: state)
        let there = Dictionary(remote.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

        // A full iCloud sync may give a reminder a new identifier. An empty list may just not be loaded yet.
        if !remote.isEmpty {
            for (id, link) in plan.state.links where there[id] == nil {
                plan.state.links[id] = nil
                if let twin = remote.first(where: { plan.state.links[$0.id] == nil && $0.title == link.title && $0.done == link.done }) {
                    plan.state.links[twin.id] = link
                } else { plan.state.kept.insert(link.task) }
            }
        }

        // Links but no task behind any of them: the task file was lost or replaced, not emptied by hand.
        // Then Reminders is the copy to trust, so nothing is removed there and the tasks come back from it.
        let present = Set(tasks.map(\.id))
        let lostLocal = !state.links.isEmpty && !state.links.values.contains { present.contains($0.task) } && (tasks.isEmpty || state.links.count > 1)

        for (id, base) in plan.state.links {
            guard let theirs = there[id] else { continue }
            guard let index = plan.tasks.firstIndex(where: { $0.id == base.task }) else {
                plan.state.links[id] = nil
                if !lostLocal { plan.remove.append(id) }
                continue
            }
            let mine = plan.tasks[index]
            var merged = mine
            if theirs.title != base.title { merged.title = theirs.title }
            if theirs.due != base.due { merged.due = theirs.due }
            if theirs.done != base.done { merged.doneAt = theirs.done ? now : nil }
            if merged != mine { merged.touchedAt = now; plan.tasks[index] = merged }
            let wanted = Remote(id: id, title: merged.title, due: merged.due, done: merged.doneAt != nil)
            if wanted != theirs { plan.update.append(wanted) }
            plan.state.link(id, to: merged)
        }

        for item in remote where plan.state.links[item.id] == nil && !item.done && !plan.remove.contains(item.id) {
            let linked = Set(plan.state.links.values.map(\.task))
            if let twin = plan.tasks.first(where: { $0.doneAt == nil && $0.title == item.title && !linked.contains($0.id) }) {
                plan.state.kept.remove(twin.id)
                plan.state.link(item.id, to: twin)
                if twin.due != item.due { plan.update.append(Remote(id: item.id, title: twin.title, due: twin.due, done: false)) }
                continue
            }
            // Said to Siri or typed on a phone, the same shorthand works.
            guard let parsed = QuickAdd.parse(item.title, now: now, calendar: calendar) else { continue }
            let task = TaskItem(parsed, due: item.due, now: now, calendar: calendar)
            plan.tasks.insert(task, at: 0)
            plan.state.link(item.id, to: task)
            if task.title != item.title || task.due != item.due { plan.update.append(Remote(id: item.id, title: task.title, due: task.due, done: false)) }
        }

        let linked = Set(plan.state.links.values.map(\.task))
        plan.create = plan.tasks.filter { $0.doneAt == nil && !linked.contains($0.id) && !plan.state.kept.contains($0.id) }
        return plan
    }
}

extension TaskItem {
    public init(_ parsed: QuickAdd, due: Date? = nil, now: Date = Date(), calendar: Calendar = .current) {
        let day = due ?? parsed.due
        self.init(title: parsed.title, steps: parsed.steps.map { Step(title: $0) }, due: day,
                  dueZone: day == nil ? nil : calendar.timeZone.identifier, createdAt: now)
        waitingOn = parsed.waitingOn
        waitUntil = parsed.waitUntil
    }
}
