import Foundation

/// One repeating job. Every timer Margin keeps runs through a `Repeater` made from one of these.
public struct Job: Hashable, Sendable {
    public let name: String
    /// Seconds between runs while the user is at the Mac.
    public let interval: TimeInterval
    /// Seconds between runs while the user is away (no input for two minutes, screen locked or displays asleep). `nil` pauses it.
    public let idleInterval: TimeInterval?
    /// Runs while the panel is closed. Jobs that only run during setup or while the panel is open say false.
    public let runsWhenClosed: Bool
    /// Starts a command line tool each time.
    public let spawnsProcess: Bool

    public var runsWhenUserIdle: Bool { idleInterval != nil }

    public init(_ name: String, every interval: TimeInterval, whenIdle idleInterval: TimeInterval? = nil, whenClosed: Bool = true, spawns: Bool = false) {
        self.name = name; self.interval = interval; self.idleInterval = idleInterval; self.runsWhenClosed = whenClosed; self.spawnsProcess = spawns
    }
}

/// The registry of every repeating job, so the cost of Margin in the background is one list that a test can add up.
public enum Schedule {
    /// Asks macOS whether Accessibility is still granted. A distributed notification does the real work; this is the backstop.
    public static let accessibilityBackstop = Job("accessibility-backstop", every: 60)
    /// Quick checks while Welcome or Settings is open, or for three minutes after Margin asked for Accessibility.
    public static let accessibilitySetup = Job("accessibility-setup", every: 2, whenIdle: 2, whenClosed: false)
    /// Notices that the user stopped using the Mac. Coming back is noticed by an event monitor, not a timer.
    public static let presence = Job("presence", every: 60)
    /// Credits the app in front and writes activity.json when something changed.
    public static let activityFlush = Job("activity-flush", every: 600)
    /// `claude agents --json`, once per signed-in folder.
    public static let sessions = Job("sessions", every: 30, whenIdle: 300, spawns: true)
    /// Account quotas, only within two hours of the panel being opened.
    public static let usage = Job("usage", every: 900, spawns: true)

    public static let jobs: [Job] = [accessibilityBackstop, accessibilitySetup, presence, activityFlush, sessions, usage]

    /// Timer wakeups per second with every job that may run in that state running.
    public static func wakeups(panelOpen: Bool = false, userIdle: Bool = false, jobs: [Job] = jobs) -> Double {
        jobs.filter { panelOpen || $0.runsWhenClosed }
            .compactMap { userIdle ? $0.idleInterval : $0.interval }
            .reduce(0) { $0 + 1 / $1 }
    }

    /// The shortest time between two process launches in that state, or nil when nothing launches.
    public static func shortestSpawnInterval(panelOpen: Bool = false, userIdle: Bool, jobs: [Job] = jobs) -> TimeInterval? {
        jobs.filter { $0.spawnsProcess && (panelOpen || $0.runsWhenClosed) }
            .compactMap { userIdle ? $0.idleInterval : $0.interval }.min()
    }
}

/// A timer for one registered job. It slows down or pauses while the user is away, as its job says.
@MainActor
public final class Repeater {
    public let job: Job
    public private(set) var isRunning = false
    /// The user is away. Set it from presence changes.
    public var userIdle = false { didSet { if userIdle != oldValue, isRunning { schedule() } } }
    private var timer: Timer?
    private let action: @MainActor () -> Void

    public init(_ job: Job, action: @escaping @MainActor () -> Void) {
        precondition(Schedule.jobs.contains(job), "Register \(job.name) in Schedule.jobs")
        self.job = job
        self.action = action
    }

    public var currentInterval: TimeInterval? { userIdle ? job.idleInterval : job.interval }

    public func start() {
        guard !isRunning else { return }
        isRunning = true
        schedule()
    }

    public func stop() {
        isRunning = false
        timer?.invalidate(); timer = nil
    }

    private func schedule() {
        timer?.invalidate(); timer = nil
        guard let interval = currentInterval else { return }
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.action() } }
        // Generous slack lets macOS fold these wakeups into others.
        timer.tolerance = max(1, interval * 0.1)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
