import AppKit
import MarginCore
import os

/// `MARGIN_DEMO=1` fills the panel with sample data and never touches the user's own. Used for screenshots.
let isDemo = ProcessInfo.processInfo.environment["MARGIN_DEMO"] == "1"

/// Overrides read from the environment, for tests and measurements that must leave the user's own data alone.
///
///     MARGIN_HEADLESS=1 MARGIN_HOME=/tmp/m MARGIN_DEFAULTS=margin.test .build/debug/Margin
///
/// Headless runs every store and timer with no window, menu bar item, hotkey, calendar or notification.
enum Env {
    private static let values = ProcessInfo.processInfo.environment
    /// Replaces ~/Library/Application Support/Margin.
    static let home: URL? = values["MARGIN_HOME"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }
    /// A UserDefaults suite that replaces the app's own preferences.
    static let defaultsSuite: String? = values["MARGIN_DEFAULTS"].flatMap { $0.isEmpty ? nil : $0 }
    static let headless = values["MARGIN_HEADLESS"] == "1"
    /// Where ~/.claude*, ~/.codex* and friends are looked for. Headless runs look in MARGIN_HOME/home instead.
    static let userHome: URL = headless ? (home ?? URL(fileURLWithPath: NSTemporaryDirectory())).appendingPathComponent("home", isDirectory: true)
                                        : FileManager.default.homeDirectoryForCurrentUser
}

/// Preferences and small state. Demo and test runs get a suite of their own.
let appDefaults: UserDefaults = isDemo ? UserDefaults(suiteName: "com.stampui.margin.demo")!
    : Env.defaultsSuite.flatMap { UserDefaults(suiteName: $0) } ?? .standard

enum AppInfo {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev" }
}

/// The last thing that went wrong with Margin's files, shown as one quiet line in the panel.
@MainActor
final class DiskStatus: ObservableObject {
    static let shared = DiskStatus()
    @Published var problem: String?
    /// The file the problem belongs to, so its next good save clears it.
    fileprivate var file: String?

    fileprivate func set(_ problem: String, for file: String) { self.problem = problem; self.file = file }
    fileprivate func cleared(_ file: String) { if self.file == file, problem != nil { problem = nil; self.file = nil } }
}

enum Disk {
    private static let log = Logger(subsystem: "com.stampui.margin", category: "disk")

    static let folder: URL = {
        let url = Env.home ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Margin", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        return url
    }()

    static func load<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        guard !isDemo, let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { return nil }
        if let value = try? JSONDecoder().decode(type, from: data) { return value }
        // Never overwrite a file we failed to understand: set it aside first.
        let aside = folder.appendingPathComponent(name + ".unreadable-\(Int(Date().timeIntervalSince1970))")
        try? FileManager.default.moveItem(at: folder.appendingPathComponent(name), to: aside)
        log.error("Could not read \(name, privacy: .public). Moved it to \(aside.lastPathComponent, privacy: .public)")
        prune(name)
        report("\(name) could not be read. A copy is kept next to it.", for: name)
        return nil
    }

    static func save<T: Encodable>(_ value: T, _ name: String) {
        guard !isDemo else { return }
        do {
            try JSONEncoder().encode(value).write(to: folder.appendingPathComponent(name), options: .atomic)
            onMain { DiskStatus.shared.cleared(name) }
        } catch {
            log.error("Could not save \(name, privacy: .public): \(error.localizedDescription, privacy: .public)")
            report("Margin could not save your \(noun(name)). Is the disk full?", for: name)
        }
    }

    /// Keeps the three newest unreadable copies of a file.
    private static func prune(_ name: String) {
        let prefix = name + ".unreadable-", files = FileManager.default
        let copies = ((try? files.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0.hasPrefix(prefix) }
            .sorted { (Int($0.dropFirst(prefix.count)) ?? 0) > (Int($1.dropFirst(prefix.count)) ?? 0) }
        for old in copies.dropFirst(3) { try? files.removeItem(at: folder.appendingPathComponent(old)) }
    }

    private static func noun(_ name: String) -> String {
        switch name {
        case "tasks.json": "tasks"
        case "drafts.json": "parked text"
        case "trusted-folders.json": "trusted folders"
        default: "data"
        }
    }

    /// Caches that are simply rebuilt stay out of the panel.
    private static let quiet: Set<String> = ["agent-scan.json", "accounts.json"]

    private static func report(_ problem: String, for name: String) {
        guard !quiet.contains(name) else { return }
        onMain { DiskStatus.shared.set(problem, for: name) }
    }

    /// Loads and saves happen on any thread; the status lives on the main one.
    private static func onMain(_ body: @escaping @MainActor () -> Void) {
        if Thread.isMainThread { MainActor.assumeIsolated(body) } else { DispatchQueue.main.async { MainActor.assumeIsolated(body) } }
    }
}

/// Finds and runs command line tools the way the user's own shell would.
/// The login shell is asked for PATH once, off the main thread; everything that needs it awaits that answer.
enum Shell {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var resolved: String?
    private static let resolving = Task.detached(priority: .utility) { () -> String in
        let found = await resolve()
        lock.withLock { resolved = found }
        return found
    }

    private static var known: [String] {
        let home = NSHomeDirectory()
        return ["\(home)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "\(home)/.bun/bin", "\(home)/.npm-global/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
    }

    private static func resolve() async -> String {
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let marker = "__MARGIN__"
        let output = await Subprocess.capture(shell, ["-lic", "printf '\(marker)%s\(marker)' \"$PATH\""], environment: ProcessInfo.processInfo.environment,
                                              directory: Disk.folder.path, timeout: 5)
        let parts = output.components(separatedBy: marker)
        var seen = Set<String>()
        return ((parts.count > 2 ? parts[1].components(separatedBy: ":") : []) + known)
            .filter { !$0.isEmpty && seen.insert($0).inserted }.joined(separator: ":")
    }

    /// The search path, once the login shell has answered.
    static func searchPath() async -> String { await resolving.value }

    /// Never waits: the full PATH once known, the usual folders until then. Reading it starts the lookup.
    static var path: String {
        lock.lock(); let value = resolved; lock.unlock()
        if let value { return value }
        _ = resolving
        return known.joined(separator: ":")
    }

    static func find(_ tool: String, also extra: [String] = []) async -> String? {
        ((await searchPath()).split(separator: ":").map { "\($0)/\(tool)" } + extra).first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private static let claudeLookup = Task.detached(priority: .utility) { await find("claude", also: ["\(NSHomeDirectory())/.claude/local/claude"]) }
    private static let codexLookup = Task.detached(priority: .utility) {
        await find("codex", also: ["/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex", "/Applications/Codex.app/Contents/Resources/codex"])
    }
    private static let antigravityLookup = Task.detached(priority: .utility) { await find("agy") }

    static var claude: String? { get async { await claudeLookup.value } }
    static var codex: String? { get async { await codexLookup.value } }
    static var antigravity: String? { get async { await antigravityLookup.value } }

    static func tool(for provider: Provider) async -> String? {
        switch provider {
        case .claude: await claude
        case .codex: await codex
        case .antigravity: await antigravity
        }
    }

    /// The user's environment, minus keys that would silently bill an API account or point at another login.
    /// Headless measurements keep the tools away from the user's own logins too.
    static func environment(for provider: Provider, home: String?) async -> [String: String] {
        Runner.environment(from: ProcessInfo.processInfo.environment, path: await searchPath(), provider: provider, home: home,
                           userHome: Env.headless ? Env.userHome.path : nil)
    }

    /// Runs a tool and returns what it printed. A tool still running after `timeout` is stopped with everything it started.
    static func capture(_ tool: String, _ arguments: [String], timeout: TimeInterval = 25, environment: [String: String],
                        input: [String] = [], until done: (@Sendable (String) -> Bool)? = nil) async -> String {
        await Subprocess.capture(tool, arguments, environment: environment, directory: Disk.folder.path, timeout: timeout, input: input, until: done)
    }
}

/// Whether someone is at the Mac: recent input, screen unlocked, displays awake, not asleep.
/// Going idle is noticed by a slow check; coming back is noticed by the first mouse event, so an empty room costs no wakeups.
@MainActor
final class Presence: ObservableObject {
    static let shared = Presence()
    /// No input for this long counts as away.
    static let idleAfter: TimeInterval = 120

    @Published private(set) var isActive = true
    private(set) var locked = false
    private var idle = false, displaysAsleep = false, asleep = false
    private var check: Repeater?
    private var monitor: Any?
    private var observers: [Any] = []

    static var secondsSinceInput: TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }

    private init() {
        guard !isDemo else { return }
        check = Repeater(Schedule.presence) { [weak self] in self?.evaluate() }
        check?.start()
        let workspace = NSWorkspace.shared.notificationCenter
        func on(_ name: Notification.Name, _ body: @escaping @MainActor (Presence) -> Void) {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if let self { body(self); self.evaluate() } }
            })
        }
        on(NSWorkspace.willSleepNotification) { $0.asleep = true }
        on(NSWorkspace.didWakeNotification) { $0.asleep = false }
        on(NSWorkspace.screensDidSleepNotification) { $0.displaysAsleep = true }
        on(NSWorkspace.screensDidWakeNotification) { $0.displaysAsleep = false }
        on(NSWorkspace.didActivateApplicationNotification) { _ in }
        observers.append(Distributed.observe("com.apple.screenIsLocked") { [weak self] in self?.locked = true; self?.evaluate() })
        observers.append(Distributed.observe("com.apple.screenIsUnlocked") { [weak self] in self?.locked = false; self?.evaluate() })
        evaluate()
    }

    /// Looks again now. Cheap: one call into the window server's input counters.
    func evaluate() {
        guard !isDemo else { return }
        idle = Self.secondsSinceInput >= Self.idleAfter
        let active = !idle && !locked && !displaysAsleep && !asleep
        check?.userIdle = !active
        watchForReturn(!active && !locked && !displaysAsleep && !asleep)
        if active != isActive { isActive = active }
    }

    /// While idle at an unlocked screen, the first mouse event means the user is back. Needs no permission.
    private func watchForReturn(_ on: Bool) {
        if on, monitor == nil {
            // Keys only where Accessibility is already granted, so this never asks for anything.
            let mask: NSEvent.EventTypeMask = ClockTrigger.isTrusted ? [.mouseMoved, .leftMouseDown, .rightMouseDown, .scrollWheel, .keyDown] : [.mouseMoved, .leftMouseDown, .rightMouseDown, .scrollWheel]
            monitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
                MainActor.assumeIsolated { self?.evaluate() }
            }
        } else if !on, let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}

/// Distributed notifications, delivered at once even while Margin is in the background.
final class Distributed: NSObject {
    private let body: @MainActor () -> Void
    private init(_ body: @escaping @MainActor () -> Void) { self.body = body }

    static func observe(_ name: String, _ body: @escaping @MainActor () -> Void) -> Distributed {
        let observer = Distributed(body)
        DistributedNotificationCenter.default().addObserver(observer, selector: #selector(fire), name: .init(name), object: nil, suspensionBehavior: .deliverImmediately)
        return observer
    }

    @objc private func fire() {
        if Thread.isMainThread { MainActor.assumeIsolated(body) } else { DispatchQueue.main.async { MainActor.assumeIsolated(self.body) } }
    }

    deinit { DistributedNotificationCenter.default().removeObserver(self) }
}

extension FileHandle {
    /// Without this, writing to a tool that already quit would end Margin too.
    func ignoreBrokenPipe() { _ = fcntl(fileDescriptor, F_SETNOSIGPIPE, 1) }
}
