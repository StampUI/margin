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
enum Shell {
    static let path: String = {
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let marker = "__MARGIN__"
        let output = capture(shell, ["-lic", "printf '\(marker)%s\(marker)' \"$PATH\""], timeout: 5, environment: ProcessInfo.processInfo.environment)
        let parts = output.components(separatedBy: marker)
        let home = NSHomeDirectory()
        let known = ["\(home)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "\(home)/.bun/bin", "\(home)/.npm-global/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
        var seen = Set<String>()
        return ((parts.count > 2 ? parts[1].components(separatedBy: ":") : []) + known)
            .filter { !$0.isEmpty && seen.insert($0).inserted }.joined(separator: ":")
    }()

    static func find(_ tool: String, also extra: [String] = []) -> String? {
        (path.split(separator: ":").map { "\($0)/\(tool)" } + extra).first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static let claude = find("claude", also: ["\(NSHomeDirectory())/.claude/local/claude"])
    static let codex = find("codex", also: [
        "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex",
        "/Applications/Codex.app/Contents/Resources/codex",
    ])
    static let antigravity = find("agy")

    static func tool(for provider: Provider) -> String? {
        switch provider {
        case .claude: claude
        case .codex: codex
        case .antigravity: antigravity
        }
    }

    /// The user's environment, minus keys that would silently bill an API account or point at another login.
    static func environment(for provider: Provider, home: String?) -> [String: String] {
        var env = ProcessInfo.processInfo.environment.filter { key, _ in
            !key.hasPrefix("CLAUDE") && !key.hasPrefix("ANTHROPIC_") && !key.hasPrefix("OPENAI_") && !key.hasPrefix("CODEX_")
        }
        env["PATH"] = path
        // Headless measurements keep the tools away from the user's own logins too.
        if Env.headless { env["HOME"] = Env.userHome.path }
        if let home { env[provider == .codex ? "CODEX_HOME" : "CLAUDE_CONFIG_DIR"] = home }
        return env
    }

    /// Runs a tool and returns what it printed. `input` lines are sent `spacing` seconds apart.
    static func capture(_ tool: String, _ arguments: [String], timeout: TimeInterval = 25,
                        environment: [String: String], input: [String] = [], until done: ((String) -> Bool)? = nil) -> String {
        let process = Process(), out = Pipe(), stdin = Pipe()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.environment = environment
        process.currentDirectoryURL = Disk.folder
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        process.standardInput = input.isEmpty ? FileHandle.nullDevice : stdin

        let lock = NSLock(), finished = DispatchSemaphore(value: 0)
        var buffer = Data(), signalled = false
        func finish() { if !signalled { signalled = true; finished.signal() } }
        out.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            lock.lock(); defer { lock.unlock() }
            if chunk.isEmpty { handle.readabilityHandler = nil; finish(); return }
            buffer.append(chunk)
            if let done, done(String(decoding: buffer, as: UTF8.self)) { finish() }
        }
        stdin.fileHandleForWriting.ignoreBrokenPipe()
        guard (try? process.run()) != nil else { return "" }
        for line in input { try? stdin.fileHandleForWriting.write(contentsOf: Data((line + "\n").utf8)) }
        _ = finished.wait(timeout: .now() + timeout)
        out.fileHandleForReading.readabilityHandler = nil
        if process.isRunning { process.terminate() }
        lock.lock(); defer { lock.unlock() }
        return String(decoding: buffer, as: UTF8.self)
    }
}

extension FileHandle {
    /// Without this, writing to a tool that already quit would end Margin too.
    func ignoreBrokenPipe() { _ = fcntl(fileDescriptor, F_SETNOSIGPIPE, 1) }
}
