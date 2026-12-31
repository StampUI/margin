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
    private var poll: Repeater?
    private var reading = false
    private var bag = Set<AnyCancellable>()

    /// Every 30 seconds while the user is at the Mac, every five minutes while away. At once when the panel opens or the user comes back.
    init() {
        if isDemo { waiting = Demo.waiting; return }
        poll = Repeater(Schedule.sessions) { [weak self] in self?.refresh() }
        Preferences.shared.$watchAgents.sink { [weak self] on in
            guard let self else { return }
            guard on else { self.poll?.stop(); self.waiting = []; return }
            self.poll?.start()
            self.refresh(on: true)
        }.store(in: &bag)
        Presence.shared.$isActive.removeDuplicates().dropFirst().sink { [weak self] active in
            MainActor.assumeIsolated {
                self?.poll?.userIdle = !active
                if active { self?.refresh() }
            }
        }.store(in: &bag)
        poll?.userIdle = !Presence.shared.isActive
    }

    func refresh() { refresh(on: Preferences.shared.watchAgents) }

    private func refresh(on: Bool) {
        guard !isDemo, on, !reading else { return }
        reading = true
        Task {
            let found = await SessionReader.waiting()
            reading = false
            guard Preferences.shared.watchAgents else { return }
            // Longest waiting first.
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
    static func waiting() async -> [(session: AgentSession, app: String?)] {
        guard let tool = await Shell.claude else { return [] }
        var seen = Set<Int32>(), found: [AgentSession] = []
        for entry in UsageReader.claudeHomes() {
            let output = await Shell.capture(tool, ["agents", "--json"], timeout: 8, environment: await Shell.environment(for: .claude, home: entry.home))
            found += AgentSession.waiting(in: output).filter { seen.insert($0.pid).inserted }
        }
        return found.map { ($0, owner(of: $0.pid)?.bundleIdentifier) }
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
