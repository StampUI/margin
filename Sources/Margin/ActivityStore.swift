import AppKit
import MarginCore

/// Counts which app is in front. App identifiers and seconds only: no window titles, no keystrokes, no network.
@MainActor
final class ActivityStore: ObservableObject {
    @Published private(set) var log: ActivityLog
    @Published private(set) var agentGrid = WeekGrid()
    /// Display-on time from before Margin was here.
    @Published private(set) var screen = WeekGrid()
    private var screenReadAt = Date.distantPast
    private var timer: Timer?
    private var unsaved = 0
    private var scanning = false
    private var locked = false
    private static let interval: TimeInterval = 15

    init() {
        log = Disk.load(ActivityLog.self, "activity.json") ?? ActivityLog()
        if isDemo { log = Demo.activity; agentGrid = Demo.agentGrid; return }
        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.locked = true } }
        center.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.locked = false } }
        timer = .scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sample() }
        }
        timer?.tolerance = 3
    }

    private func sample() {
        guard Preferences.shared.trackApps, !locked,
              CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!) < 120,
              let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier, app != "com.apple.loginwindow" else { return }
        log.record(app: app, seconds: Self.interval, at: Date())
        unsaved += 1
        if unsaved >= 8 { save() }
    }

    func save() { unsaved = 0; Disk.save(log, "activity.json") }
    func clear() { log = ActivityLog(); save() }

    func refresh() {
        guard !isDemo else { return }
        if !log.coversWeek(), Date().timeIntervalSince(screenReadAt) > 6 * 3_600 {
            screenReadAt = Date()
            Task {
                screen = await Task.detached(priority: .utility) {
                    ScreenHistory.grid(from: Shell.capture("/usr/bin/pmset", ["-g", "log"], environment: [:]))
                }.value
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
                autoreleasepool {
                    guard let handle = try? FileHandle(forReadingFrom: url) else { return }
                    defer { try? handle.close() }
                    try? handle.seek(toOffset: UInt64(entry.offset))
                    guard let data = try? handle.readToEnd() else { return }
                    let found = TranscriptScan.scan(data)
                    entry.offset += found.consumed
                    entry.hours.merge(found.hours, uniquingKeysWith: +)
                }
                cache[url.path] = entry
            }
        }
        cache = cache.filter { live.contains($0.key) }
        Disk.save(cache, "agent-scan.json")
        var grid = WeekGrid()
        for entry in cache.values {
            for (hour, count) in entry.hours { TranscriptScan.date(hour: hour).map { grid.add(Double(count), at: $0, now: now) } }
        }
        return grid
    }
}
