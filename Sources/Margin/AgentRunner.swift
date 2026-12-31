import AppKit
import MarginCore
import UserNotifications

enum Notify {
    static func send(_ title: String, _ body: String) {
        guard !isDemo, !Env.headless, Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title; content.body = body; content.sound = .default
            center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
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
    @Published var folder: URL? { didSet { if folder != oldValue { session = nil; if !isDemo { appDefaults.set(folder?.path, forKey: "agentFolder") } } } }
    /// `nil` picks the account with the most room left.
    @Published var accountID: String? { didSet { session = nil } }
    @Published var access: AgentAccess = .edit
    var onFinish: ((String, Bool) -> Void)?

    private var process: Subprocess?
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
        if let path = appDefaults.string(forKey: "agentFolder"), FileManager.default.fileExists(atPath: path) { folder = URL(fileURLWithPath: path) }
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
        let home = Env.userHome.path, files = FileManager.default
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
        guard let account else {
            phase = .finished(usage.accounts.isEmpty ? "No AI account found. Sign in to Claude Code or Codex first." : "Every account is at its limit.", ok: false)
            return
        }
        usedAccount = usage.name(account)
        phase = .running("Starting")
        let id = UUID()
        run = id
        Task {
            let tool = await Shell.tool(for: account.provider)
            let environment = await Shell.environment(for: account.provider, home: account.home)
            guard id == run, isRunning else { return }
            guard let tool else {
                let product = switch account.provider { case .claude: "Claude Code"; case .codex: "Codex"; case .antigravity: "Antigravity" }
                phase = .finished("\(product) is not installed.", ok: false)
                return
            }
            launch(tool, Runner.arguments(for: account.provider, access: access, resume: session?.id), environment: environment, prompt: prompt, folder: folder, account: account, run: id)
        }
    }

    private func launch(_ tool: String, _ arguments: [String], environment: [String: String], prompt: String, folder: URL, account: AccountUsage, run id: UUID) {
        let process: Subprocess
        do {
            process = try Subprocess.spawn(tool, arguments, environment: environment, directory: folder.path, input: true, errors: true)
        } catch { phase = .finished("\(error)", ok: false); return }
        self.process = process
        if let input = process.input {
            DispatchQueue.global().async {
                try? input.write(contentsOf: Data(prompt.utf8))
                try? input.close()
            }
        }
        Task.detached {
            let errors = process.errors
            async let problem: Data = errors == nil ? Data() : Subprocess.readAll(errors!, limit: 4_096)
            var answer: String?
            do {
                for try await line in process.output.bytes.lines {
                    if account.provider == .codex, let text = AgentStream.codexMessage(line) { answer = text }
                    let events = AgentStream.parse(line, provider: account.provider)
                    if !events.isEmpty { await self.receive(events, run: id, account: account) }
                }
            } catch {}
            let code = await process.exitCode()
            let stderr = String(decoding: (await problem).suffix(600), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            await self.ended(run: id, account: account, answer: answer, stderr: stderr, code: code)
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

    /// Stops the job and everything it started: interrupt first, then terminate the whole process group.
    func stop() {
        guard let process else { if isDemo { phase = .idle } else if isRunning { run = UUID(); phase = .finished("Stopped", ok: false) }; return }
        run = UUID()
        self.process = nil
        phase = .finished("Stopped", ok: false)
        process.signal(SIGINT)
        DispatchQueue.global().asyncAfter(deadline: .now() + 2) { process.signal(SIGTERM) }
        DispatchQueue.global().asyncAfter(deadline: .now() + 6) { process.signal(SIGKILL) }
    }

    func quit() { process?.signal(SIGTERM) }
    func clear() { if !isRunning { session = nil; phase = .idle; usedAccount = nil } }
}
