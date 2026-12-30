import Foundation
import MarginCore

@MainActor
final class TaskStore: ObservableObject {
    @Published private(set) var tasks: [TaskItem]
    @Published private(set) var undoLabel: String?
    private var history: [[TaskItem]] = []
    private var undoTimer: Timer?

    init() { tasks = isDemo ? Demo.tasks : Disk.load([TaskItem].self, "tasks.json") ?? [] }

    var arranged: [TaskItem] { TaskOrder.arrange(tasks) }
    var waiting: [TaskItem] { TaskOrder.waiting(tasks) }

    /// Called when the panel opens: the forgotten task on show starts its turn, so the next one follows in a few days.
    func beginTurn() {
        guard !isDemo, let task = TaskOrder.forgotten(tasks), !task.hasTurn(now: Date()), let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].turnAt = Date()
        Disk.save(tasks, "tasks.json")
    }

    /// Takes in changes made on the phone. Older undo steps no longer fit, so they go.
    func merge(_ merged: [TaskItem]) {
        history = []; undoLabel = nil
        tasks = merged
        Disk.save(tasks, "tasks.json")
    }

    private func change(_ label: String? = nil, _ edit: (inout [TaskItem]) -> Void) {
        history.append(tasks)
        if history.count > 30 { history.removeFirst() }
        edit(&tasks)
        Disk.save(tasks, "tasks.json")
        undoTimer?.invalidate()
        undoLabel = label
        guard label != nil else { return }
        undoTimer = .scheduledTimer(withTimeInterval: 6, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.undoLabel = nil }
        }
    }

    private func edit(_ id: UUID, _ label: String? = nil, _ body: (inout TaskItem) -> Void) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        change(label) { body(&$0[index]); $0[index].touchedAt = Date() }
    }

    @discardableResult
    func add(_ text: String) -> UUID? {
        guard let parsed = QuickAdd.parse(text) else { return nil }
        let task = TaskItem(parsed)
        change { $0.insert(task, at: 0) }
        return task.id
    }

    func complete(_ id: UUID) { edit(id, "Done") { $0.doneAt = Date() } }
    func delete(_ id: UUID) { change("Deleted") { $0.removeAll { $0.id == id } } }
    func touch(_ id: UUID) { edit(id) { _ in } }
    func setDue(_ id: UUID, _ due: Date?) { edit(id) { $0.due = due } }

    /// `days` counts working days. `nil` ends the wait.
    func wait(_ id: UUID, days: Int?) {
        edit(id, days == nil ? nil : "Waiting") { task in
            task.waitUntil = days.map { TaskOrder.addWorkingDays($0, to: Date()) }
            if days == nil { task.waitingOn = nil }
        }
    }

    func moveToTop(_ id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        change { let task = $0.remove(at: index); $0.insert(task, at: 0) }
    }

    /// Editing accepts the same shorthand as adding, so "… friday" sets a date here too.
    func rename(_ id: UUID, _ text: String) {
        guard let parsed = QuickAdd.parse(text) else { return }
        edit(id) {
            $0.title = parsed.title
            if let due = parsed.due { $0.due = due }
            if let until = parsed.waitUntil { $0.waitUntil = until; $0.waitingOn = parsed.waitingOn }
            $0.steps += parsed.steps.map { Step(title: $0) }
        }
    }

    func addStep(_ id: UUID, _ text: String) {
        let titles = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if !titles.isEmpty { edit(id) { $0.steps += titles.map { Step(title: $0) } } }
    }

    func toggleStep(_ id: UUID, _ step: UUID) {
        edit(id) { task in task.steps.firstIndex { $0.id == step }.map { task.steps[$0].done.toggle() } }
    }

    func deleteStep(_ id: UUID, _ step: UUID) { edit(id, "Deleted") { $0.steps.removeAll { $0.id == step } } }

    func addFocus(_ id: UUID, seconds: Double) { edit(id) { $0.focusSeconds += seconds } }

    func undo() {
        guard let last = history.popLast() else { return }
        tasks = last
        undoLabel = nil
        Disk.save(tasks, "tasks.json")
    }
}

@MainActor
final class FocusTimer: ObservableObject {
    @Published private(set) var taskID: UUID?
    @Published private(set) var title = ""
    @Published private(set) var endsAt = Date()
    private(set) var length: Double = 0
    private var timer: Timer?
    private let tasks: TaskStore

    init(tasks: TaskStore) { self.tasks = tasks }
    var isRunning: Bool { taskID != nil }

    func start(_ task: TaskItem, minutes: Int) {
        stop()
        length = Double(minutes) * 60
        endsAt = Date().addingTimeInterval(length)
        title = task.title
        taskID = task.id
        timer = .scheduledTimer(withTimeInterval: length, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                Notify.send("Focus complete", self.title)
                self.stop()
            }
        }
    }

    func stop() {
        guard let id = taskID else { return }
        timer?.invalidate()
        let spent = length - max(0, endsAt.timeIntervalSinceNow)
        taskID = nil
        if spent >= 60 { tasks.addFocus(id, seconds: spent) }
    }
}
