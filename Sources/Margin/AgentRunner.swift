import AppKit
import MarginCore
import UserNotifications

enum Notify {
    static func send(_ title: String, _ body: String) {
        guard !isDemo, Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title; content.body = body; content.sound = .default
            center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
        }
    }
}

enum AgentAccess: String, CaseIterable, Identifiable {
    case read = "Read", edit = "Edit", full = "Full"
    var id: String { rawValue }
    var detail: String {
        switch self {
        case .read: "Read only: answers, changes nothing"
        case .edit: "Edit: may change files in the folder"
        case .full: "Full: may run any command, never asks"
        }
    }
    var symbol: String {
        switch self {
        case .read: "eye"
        case .edit: "pencil"
        case .full: "bolt"
        }
    }
}

/// Runs one job at a time through the user's own Claude Code or Codex.
@MainActor
final class AgentRunner: ObservableObject {
    enum Phase: Equatable { case idle, running(String), finished(String, ok: Bool) }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var startedAt = Date()
    @Published private(set) var lastPrompt = ""
    @Published private(set) var usedAccount: String?
    @Published private(set) var recentFolders: [URL] = []
    @Published var folder: URL? { didSet { if folder != oldValue { session = nil; if !isDemo { UserDefaults.standard.set(folder?.path, forKey: "agentFolder") } } } }
    /// `nil` picks the account with the most room left.
    @Published var accountID: String? { didSet { session = nil } }
    @Published var access: AgentAccess = .edit
    var onFinish: ((String, Bool) -> Void)?

    private var process: Process?
    private var session: (id: String, account: AccountUsage)?
    private var run = UUID()
    /// Accounts that already turned this job down.
    private var tried = Set<String>()
    private let usage: UsageStore

    init(usage: UsageStore) {
        self.usage = usage
        if isDemo {
            folder = URL(fileURLWithPath: NSHomeDirectory() + "/Developer/northwind")
            lastPrompt = "Fix the failing checkout test"
            phase = .running("Running npm test"); startedAt = Date().addingTimeInterval(-48); usedAccount = "alex"
            return
        }
        #if DEBUG
        // Lets a test drive one real job without touching the interface.
        if let job = ProcessInfo.processInfo.environment["MARGIN_JOB"] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.trace(job) }
        }
        #endif
        if let path = UserDefaults.standard.string(forKey: "agentFolder"), FileManager.default.fileExists(atPath: path) { folder = URL(fileURLWithPath: path) }
    }

    #if DEBUG
    private func trace(_ job: String) {
        onFinish = { print("finished ok=\($1):", $0); exit(0) }
        let watch = $phase.sink { print("phase:", $0); fflush(stdout) }
        send(job)
        DispatchQueue.main.asyncAfter(deadline: .now() + 120) { watch.cancel(); exit(1) }
    }
    #endif

    var isRunning: Bool { if case .running = phase { true } else { false } }

    func loadFolders() {
        guard !isDemo else { return }
        Task {
            recentFolders = await Task.detached(priority: .utility) { Self.findFolders() }.value
            if folder == nil { folder = recentFolders.first }
        }
    }

    /// Folders the user already works in with Claude Code, most recent first.
    nonisolated private static func findFolders() -> [URL] {
        let home = NSHomeDirectory(), files = FileManager.default
        var latest: [String: Date] = [:]
        for name in ((try? files.contentsOfDirectory(atPath: home)) ?? []) where name.hasPrefix(".claude") {
            let config = name == ".claude" ? "\(home)/.claude.json" : "\(home)/\(name)/.claude.json"
            guard let data = files.contents(atPath: config), let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let projects = root["projects"] as? [String: Any] else { continue }
            for path in projects.keys where path != home && path.hasPrefix(home) && !path.contains("/.") {
                let folder = String(path.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" })
                guard let used = (try? files.attributesOfItem(atPath: "\(home)/\(name)/projects/\(folder)"))?[.modificationDate] as? Date else { continue }
                latest[path] = max(latest[path] ?? .distantPast, used)
            }
        }
        return latest.sorted { $0.value > $1.value }.map(\.key).filter { files.fileExists(atPath: $0) }.prefix(8).map { URL(fileURLWithPath: $0) }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false; panel.prompt = "Use folder"
        panel.level = .screenSaver
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK { folder = panel.url }
    }

    func send(_ prompt: String) {
        guard !isRunning, let folder else { return }
        lastPrompt = prompt
        startedAt = Date()
        tried = []
        start(prompt, in: folder)
    }

    private func start(_ prompt: String, in folder: URL) {
        let account = session?.account ?? usage.accounts.first { $0.id == accountID } ?? usage.best(excluding: tried)
        guard let account, let tool = Shell.tool(for: account.provider) else {
            phase = .finished(usage.accounts.isEmpty ? "No AI account found. Sign in to Claude Code or Codex first." : "Every account is at its limit.", ok: false)
            return
        }
        usedAccount = usage.name(account)
        phase = .running("Starting")
        launch(tool, arguments(for: account), prompt: prompt, folder: folder, account: account)
    }

    private func arguments(for account: AccountUsage) -> [String] {
        if account.provider == .codex {
            // Set as config, not flags, because `resume` accepts only config.
            let sandbox = switch access { case .read: "read-only"; case .edit: "workspace-write"; case .full: "danger-full-access" }
            let options = ["--json", "--skip-git-repo-check", "-c", "sandbox_mode=\"\(sandbox)\"", "-c", "approval_policy=\"never\""]
            return ["exec"] + (session.map { ["resume"] + options + [$0.id, "-"] } ?? options + ["-"])
        }
        let mode = switch access { case .read: "plan"; case .edit: "acceptEdits"; case .full: "bypassPermissions" }
        return ["-p", "--output-format", "stream-json", "--verbose", "--permission-mode", mode] + (session.map { ["--resume", $0.id] } ?? [])
    }

    private func launch(_ tool: String, _ arguments: [String], prompt: String, folder: URL, account: AccountUsage) {
        let id = UUID(), process = Process(), out = Pipe(), errors = Pipe(), input = Pipe()
        run = id
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.currentDirectoryURL = folder
        process.environment = Shell.environment(for: account.provider, home: account.home)
        process.standardInput = input; process.standardOutput = out; process.standardError = errors
        input.fileHandleForWriting.ignoreBrokenPipe()
        do { try process.run() } catch { phase = .finished(error.localizedDescription, ok: false); return }
        self.process = process
        DispatchQueue.global().async {
            try? input.fileHandleForWriting.write(contentsOf: Data(prompt.utf8))
            try? input.fileHandleForWriting.close()
        }
        Task.detached {
            async let problem = Task.detached { String(decoding: errors.fileHandleForReading.readDataToEndOfFile().suffix(600), as: UTF8.self) }.value
            var answer: String?
            do {
                for try await line in out.fileHandleForReading.bytes.lines {
                    if account.provider == .codex, let text = AgentStream.codexMessage(line) { answer = text }
                    let events = AgentStream.parse(line, provider: account.provider)
                    if !events.isEmpty { await self.receive(events, run: id, account: account) }
                }
            } catch {}
            process.waitUntilExit()
            let stderr = await problem.trimmingCharacters(in: .whitespacesAndNewlines)
            await self.ended(run: id, account: account, answer: answer, stderr: stderr, code: process.terminationStatus)
        }
    }

    private func receive(_ events: [AgentEvent], run id: UUID, account: AccountUsage) {
        guard id == run, isRunning else { return }
        for event in events {
            switch event {
            case .session(let session): self.session = (session, account)
            case .status(let text): if phase != .running(text) { phase = .running(text) }
            case .finished(let text, let ok): finish(text, ok: ok, account: account)
            }
        }
    }

    private func ended(run id: UUID, account: AccountUsage, answer: String?, stderr: String, code: Int32) {
        guard id == run, isRunning else { return }
        if code == 0 { finish(answer ?? "Done", ok: true, account: account) } else { finish(stderr.isEmpty ? "Stopped with code \(code)" : stderr, ok: false, account: account) }
    }

    private func finish(_ text: String, ok: Bool, account: AccountUsage) {
        process = nil
        // On Auto, a login that expired or ran out hands the job to the next account.
        if !ok, accountID == nil, AgentStream.isAccountProblem(text), let folder {
            tried.insert(account.id)
            if usage.best(excluding: tried) != nil {
                session = nil
                return start(lastPrompt, in: folder)
            }
        }
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        phase = .finished(clean.isEmpty ? "Done" : clean, ok: ok)
        onFinish?(clean, ok)
        usage.refresh(ifOlderThan: 30)
    }

    func stop() {
        guard let process else { if isDemo { phase = .idle }; return }
        run = UUID()
        self.process = nil
        phase = .finished("Stopped", ok: false)
        process.interrupt()
        DispatchQueue.global().asyncAfter(deadline: .now() + 2) { if process.isRunning { process.terminate() } }
    }

    func quit() { process?.terminate() }
    func clear() { if !isRunning { session = nil; phase = .idle; usedAccount = nil } }
}
