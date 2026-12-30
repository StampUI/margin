import AppKit
import Combine
import MarginCore

/// Watches for Claude Code sessions, started in any app, that stopped to wait for the user.
@MainActor
final class SessionStore: ObservableObject {
    struct Item: Identifiable, Equatable {
        var session: AgentSession
        var since: Date
        /// The app the session runs in, if there is one to bring forward.
        var app: String?
        var id: Int32 { session.pid }
    }

    @Published private(set) var waiting: [Item] = []
    private var timer: Timer?
    private var reading = false
    private var bag: AnyCancellable?

    init() {
        if isDemo { waiting = Demo.waiting; return }
        bag = Preferences.shared.$watchAgents.sink { [weak self] on in
            self?.timer?.invalidate(); self?.timer = nil
            guard on else { self?.waiting = []; return }
            self?.timer = .scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } }
            self?.timer?.tolerance = 8
            self?.refresh(on: true)
        }
    }

    func refresh() { refresh(on: Preferences.shared.watchAgents) }

    private func refresh(on: Bool) {
        guard !isDemo, on, !reading else { return }
        reading = true
        Task {
            let found = await Task.detached(priority: .utility) { SessionReader.waiting() }.value
            reading = false
            guard Preferences.shared.watchAgents else { return }
            let next = found.map { item in Item(session: item.session, since: waiting.first { $0.id == item.session.pid }?.since ?? Date(), app: item.app) }
                .sorted { ($0.since, $0.id) < ($1.since, $1.id) }
            if next != waiting { waiting = next }
        }
    }

    func open(_ item: Item) {
        if let owner = SessionReader.owner(of: item.id) { owner.activate() }
        else { NSWorkspace.shared.open(URL(fileURLWithPath: item.session.folder)) }
    }
}

enum SessionReader {
    /// Asks Claude Code itself, once per signed-in folder. Takes about a tenth of a second each.
    static func waiting() -> [(session: AgentSession, app: String?)] {
        guard let tool = Shell.claude else { return [] }
        var seen = Set<Int32>()
        return UsageReader.claudeHomes().flatMap { entry in
            AgentSession.waiting(in: Shell.capture(tool, ["agents", "--json"], timeout: 8, environment: Shell.environment(for: .claude, home: entry.home)))
        }
        .filter { seen.insert($0.pid).inserted }
        .map { ($0, owner(of: $0.pid)?.bundleIdentifier) }
    }

    /// Walks up from the session to the first real app: a terminal, an editor, T3 Code.
    static func owner(of pid: Int32) -> NSRunningApplication? {
        var current = pid
        for _ in 0..<12 {
            if let app = NSRunningApplication(processIdentifier: current), app.activationPolicy == .regular { return app }
            var info = proc_bsdinfo()
            guard proc_pidinfo(current, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size)) > 0, info.pbi_ppid > 1 else { return nil }
            current = Int32(info.pbi_ppid)
        }
        return nil
    }
}
