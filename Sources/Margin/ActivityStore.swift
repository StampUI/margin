import AppKit
import Combine
import MarginCore

/// Counts which app is in front. App identifiers and seconds only: no window titles, no keystrokes, no network.
///
/// Time is counted from app switches rather than by sampling: the app in front is credited when it loses the front,
/// when the user goes away, every ten minutes and before a save. activity.json is written at most every ten minutes, on sleep and on quit.
@MainActor
final class ActivityStore: ObservableObject {
    @Published private(set) var log: ActivityLog
    @Published private(set) var agentGrid = WeekGrid()
    /// Display-on time from before Margin was here.
    @Published private(set) var screen = WeekGrid()
    private var screenReadAt = Date.distantPast
    private var flush: Repeater?
    private var front: (app: String, since: Date)?
    private var dirty = false
    private var savedAt = Date()
    private var scanning = false
    private var observers: [Any] = []
    private var bag: AnyCancellable?

    init() {
        log = Disk.load(ActivityLog.self, "activity.json") ?? ActivityLog()
        if isDemo { log = Demo.activity; agentGrid = Demo.agentGrid; return }
        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(workspace.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier
            MainActor.assumeIsolated { self?.switched(to: app) }
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.save() }
        })
        flush = Repeater(Schedule.activityFlush) { [weak self] in self?.credit(); if self?.dirty == true { self?.save() } }
        flush?.start()
        bag = Presence.shared.$isActive.removeDuplicates().sink { [weak self] active in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.flush?.userIdle = !active
                if active { self.switched(to: NSWorkspace.shared.frontmostApplication?.bundleIdentifier) } else { self.stopCounting() }
            }
        }
    }

    /// Whether time spent now counts at all.
    private var counting: Bool { Preferences.shared.trackApps && Presence.shared.isActive }

    private func switched(to app: String?) {
        credit()
        front = nil
        guard counting, let app, app != "com.apple.loginwindow" else { return }
        front = (app, Date())
    }

    /// Credits the app in front up to now and keeps counting.
    private func credit() {
        guard let front else { return }
        let now = Date()
        self.front = (front.app, now)
        guard Preferences.shared.trackApps, now > front.since else { return }
        log.record(app: front.app, from: front.since, to: now)
        dirty = true
        if now.timeIntervalSince(savedAt) >= 600 { save() }
    }

    /// The user left, locked the screen or the displays slept. Time counts up to two minutes after the last input, as before.
    private func stopCounting() {
        guard let front else { return }
        let lastInput = Date().addingTimeInterval(-Presence.secondsSinceInput)
        let end = Presence.shared.locked ? Date() : min(Date(), lastInput.addingTimeInterval(Presence.idleAfter))
        if Preferences.shared.trackApps, end > front.since {
            log.record(app: front.app, from: front.since, to: end)
            dirty = true
        }
        self.front = nil
        save()
    }

    func save() {
        guard !isDemo else { return }
        // Before credit(), which saves when the last save is ten minutes old: the other way round they call each other forever.
        savedAt = Date()
        credit()
        guard dirty else { return }
        dirty = false
        Disk.save(log, "activity.json")
    }

    func clear() { log = ActivityLog(); front = front.map { ($0.app, Date()) }; dirty = true; save() }

    func refresh() {
        guard !isDemo else { return }
        credit()
        if !log.coversWeek(), Date().timeIntervalSince(screenReadAt) > 6 * 3_600 {
            screenReadAt = Date()
            Task {
                let power = await Shell.capture("/usr/bin/pmset", ["-g", "log"], environment: [:])
                screen = await Task.detached(priority: .utility) { ScreenHistory.grid(from: power) }.value
            }
        }
        scanAgents()
    }

    private func scanAgents() {
        guard !scanning else { return }
        scanning = true
        Task {
            agentGrid = await Task.detached(priority: .background) { AgentScan.run() }.value
            scanning = false
        }
    }
}

enum AgentScan {
    struct Entry: Codable { var offset: Int; var hours: [String: Int] }

    static func run() -> WeekGrid {
        let now = Date(), cutoff = now.addingTimeInterval(-7 * 86_400), root = Env.userHome.path, files = FileManager.default
        var cache = Disk.load([String: Entry].self, "agent-scan.json") ?? [:]
        let homes = (try? files.contentsOfDirectory(atPath: root)) ?? []
        let roots = homes.filter { $0.hasPrefix(".claude") }.map { "\(root)/\($0)/projects" } + homes.filter { $0.hasPrefix(".codex") }.map { "\(root)/\($0)/sessions" }
        var live = Set<String>()
        for folder in roots {
            guard let walker = files.enumerator(at: URL(fileURLWithPath: folder), includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey]) else { continue }
            for case let url as URL in walker where url.pathExtension == "jsonl" {
                guard let info = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
                      let changed = info.contentModificationDate, changed > cutoff, let size = info.fileSize else { continue }
                live.insert(url.path)
                var entry = cache[url.path] ?? Entry(offset: 0, hours: [:])
                if size < entry.offset { entry = Entry(offset: 0, hours: [:]) }
                guard size > entry.offset else { continue }
                if let found = TranscriptScan.scan(file: url, from: entry.offset) {
                    entry.offset = found.offset
                    entry.hours.merge(found.hours, uniquingKeysWith: +)
                }
                cache[url.path] = entry
            }
        }
        cache = cache.filter { live.contains($0.key) }
        // Only the last seven days are shown, so older hours are dropped instead of carried forever.
        cache = cache.mapValues { Entry(offset: $0.offset, hours: TranscriptScan.pruned($0.hours, before: cutoff)) }
        Disk.save(cache, "agent-scan.json")
        var grid = WeekGrid()
        for entry in cache.values {
            for (hour, count) in entry.hours { TranscriptScan.date(hour: hour).map { grid.add(Double(count), at: $0, now: now) } }
        }
        return grid
    }
}
