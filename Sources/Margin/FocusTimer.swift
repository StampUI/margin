import Foundation
import MarginCore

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
