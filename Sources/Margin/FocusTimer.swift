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
                let hidden = self.taskID.map { Privacy.shared.hides("task:\($0)", in: .tasks) } ?? Privacy.shared.hides(.tasks)
                Notify.send("Focus complete", hidden ? "" : self.title)
                self.stop()
            }
        }
    }

    func stop() {
        guard let id = taskID else { return }
        timer?.invalidate()
        let spent = length - max(0, endsAt.timeIntervalSinceNow)
        taskID = nil
        if spent >= 60 {
            tasks.addFocus(id, seconds: spent)
            if !isDemo { appDefaults.set(DayClose.record(spent, at: Date(), in: Self.days), forKey: Self.key) }
        }
    }

    private static let key = "focusByDay"
    /// Focus seconds by day ("2026-12-31"), the last 14 days.
    private static var days: [String: Double] { appDefaults.dictionary(forKey: key) as? [String: Double] ?? [:] }

    /// Focus time on the day of `date`, the running one included.
    func seconds(on date: Date) -> Double {
        let running = isRunning && Calendar.current.isDate(date, inSameDayAs: Date()) ? max(0, length - max(0, endsAt.timeIntervalSinceNow)) : 0
        return (Self.days[DayClose.dayKey(date)] ?? 0) + running
    }
}
