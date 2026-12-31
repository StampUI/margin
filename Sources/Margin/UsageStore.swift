import AppKit
import Combine
import MarginCore

@MainActor
final class UsageStore: ObservableObject {
    @Published private(set) var accounts: [AccountUsage]
    @Published private(set) var isRefreshing = false
    @Published private(set) var names: [String: String]
    private var samples: [String: [Forecast.Sample]] = [:]
    private var lastRefresh = Date.distantPast
    private var openedAt = Date.distantPast
    private var background: Repeater?
    private var bag: AnyCancellable?

    /// Quotas refresh in the background only within two hours of the panel being opened, and never while the user is away.
    init() {
        accounts = isDemo ? Demo.accounts : Disk.load([AccountUsage].self, "accounts.json") ?? []
        names = Disk.load([String: String].self, "account-names.json") ?? [:]
        guard !isDemo else { return }
        background = Repeater(Schedule.usage) { [weak self] in
            guard let self else { return }
            guard Date().timeIntervalSince(self.openedAt) < 7_200 else { self.background?.stop(); return }
            self.refresh(ifOlderThan: 600)
        }
        bag = Presence.shared.$isActive.removeDuplicates().sink { [weak self] active in MainActor.assumeIsolated { self?.background?.userIdle = !active } }
    }

    /// The panel opened: a reading older than five minutes is renewed, and background refreshes run for the next two hours.
    func panelOpened() {
        guard !isDemo else { return }
        openedAt = Date()
        background?.start()
        refresh(ifOlderThan: 300)
    }

    func name(_ account: AccountUsage) -> String { names[account.id] ?? account.shortName }

    func rename(_ id: String, _ name: String) {
        names[id] = name.isEmpty ? nil : name
        Disk.save(names, "account-names.json")
    }

    /// The account that can work longest before it hits a limit.
    func best(excluding tried: Set<String> = []) -> AccountUsage? {
        accounts.filter { !tried.contains($0.id) && $0.provider != .antigravity && ($0.left() ?? 0) > 0.02 }
            .max { ($0.left() ?? 0) < ($1.left() ?? 0) }
    }

    /// When the five-hour quota runs out at the current pace, if that is before it resets.
    func runsOut(_ account: AccountUsage) -> Date? {
        guard !isDemo else { return account.id == "2" ? Demo.at(100) : nil }
        return Forecast.runsOut(samples[account.id] ?? [])
    }

    private func remember(_ accounts: [AccountUsage]) {
        for account in accounts {
            guard let at = account.readAt, let window = account.windows.first(where: { $0.label == "5h" }), at > (samples[account.id]?.last?.at ?? .distantPast) else { continue }
            samples[account.id] = ((samples[account.id] ?? []) + [.init(at: at, used: window.used, resetsAt: window.resetsAt)]).suffix(24)
        }
    }

    func refresh(ifOlderThan age: TimeInterval = 180) {
        guard !isDemo, !isRefreshing, Date().timeIntervalSince(lastRefresh) > age else { return }
        isRefreshing = true
        let previous = accounts
        Task {
            let fresh = await Task.detached(priority: .utility) { await UsageReader.readAll(previous: previous) }.value
            accounts = fresh
            remember(fresh)
            Disk.save(fresh, "accounts.json")
            lastRefresh = Date()
            isRefreshing = false
        }
    }
}

enum UsageReader {
    static func readAll(previous: [AccountUsage]) async -> [AccountUsage] {
        await withTaskGroup(of: (Int, [AccountUsage]).self) { group in
            group.addTask { (0, await claude()) }
            for (index, home) in await codexHomes().enumerated() { group.addTask { (1 + index, await codex(home: home)) } }
            group.addTask { (99, await antigravity()) }
            var found: [(Int, [AccountUsage])] = []
            for await item in group { found.append(item) }
            var accounts = found.sorted { $0.0 < $1.0 }.flatMap(\.1)
            // Offline or mid-update: keep the last good reading instead of an empty bar.
            for index in accounts.indices where accounts[index].windows.isEmpty && accounts[index].signedOut != true {
                if let old = previous.first(where: { $0.id == accounts[index].id }) {
                    accounts[index].windows = old.windows
                    accounts[index].readAt = old.readAt
                }
            }
            return accounts
        }
    }

    // MARK: Claude

    /// Every folder that works as a CLAUDE_CONFIG_DIR: `~/.claude` and any sibling holding a signed-in config.
    static func claudeHomes() -> [(home: String?, config: URL)] {
        let root = Env.userHome
        let siblings = ((try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? [])
            .filter { $0.hasPrefix(".claude") }.sorted()
            .map { root.appendingPathComponent($0) }
            .filter { FileManager.default.fileExists(atPath: $0.appendingPathComponent(".claude.json").path) }
        return [(nil, root.appendingPathComponent(".claude.json"))] + siblings.map { ($0.path, $0.appendingPathComponent(".claude.json")) }
    }

    private static func claude() async -> [AccountUsage] {
        guard let tool = await Shell.claude else { return [] }
        let environments = await withTaskGroup(of: (Int, [String: String]).self) { group in
            for (index, entry) in claudeHomes().enumerated() { group.addTask { (index, await Shell.environment(for: .claude, home: entry.home)) } }
            var all: [Int: [String: String]] = [:]
            for await (index, env) in group { all[index] = env }
            return all
        }
        let accounts = await withTaskGroup(of: (Int, AccountUsage?).self) { group in
            for (index, entry) in claudeHomes().enumerated() {
                group.addTask {
                    guard let before = try? Data(contentsOf: entry.config), UsageParser.claudeProfile(before) != nil else { return (index, nil) }
                    let started = Date()
                    let answer = await Shell.capture(tool, ["-p", "/usage", "--output-format", "json", "--no-session-persistence"],
                                                     environment: environments[index] ?? [:])
                    let after = (try? Data(contentsOf: entry.config)) ?? before
                    guard let profile = UsageParser.claudeProfile(after) else { return (index, nil) }
                    let reading = UsageParser.claudeWindows(after)
                    // The CLI answered yet left an old reading in place: this login no longer works.
                    let signedOut = answer.contains("\"result\"") && (reading?.readAt ?? .distantPast) < started.addingTimeInterval(-900)
                    return (index, AccountUsage(id: "claude/" + profile.key, provider: .claude, name: profile.email, plan: profile.plan,
                                                home: entry.home, windows: signedOut ? [] : reading?.windows ?? [], readAt: reading?.readAt, signedOut: signedOut))
                }
            }
            var all: [(Int, AccountUsage)] = []
            for await case let (index, account?) in group { all.append((index, account)) }
            return all.sorted { $0.0 < $1.0 }.map(\.1)
        }
        // The same login can live in several folders. Keep the one with the newest reading.
        var unique: [AccountUsage] = []
        for account in accounts {
            if let index = unique.firstIndex(where: { $0.id == account.id }) {
                if (account.readAt ?? .distantPast) > (unique[index].readAt ?? .distantPast) { unique[index] = account }
            } else { unique.append(account) }
        }
        return unique
    }

    // MARK: Codex

    private static func codexHomes() async -> [String?] {
        guard await Shell.codex != nil else { return [] }
        let root = Env.userHome.path
        let homes = ((try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []).filter { $0.hasPrefix(".codex") }.sorted()
            .map { root + "/" + $0 }.filter { FileManager.default.fileExists(atPath: $0 + "/auth.json") }
        return homes.map { $0 == root + "/.codex" ? nil : $0 }
    }

    private static func codex(home: String?) async -> [AccountUsage] {
        guard let tool = await Shell.codex else { return [] }
        let version = AppInfo.version.filter { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" }
        let output = await Shell.capture(tool, ["app-server"], environment: await Shell.environment(for: .codex, home: home), input: [
            #"{"id":1,"method":"initialize","params":{"clientInfo":{"name":"margin","title":"Margin","version":"\#(version)"}}}"#,
            #"{"method":"initialized"}"#,
            #"{"id":2,"method":"account/read","params":{}}"#,
            #"{"id":3,"method":"account/rateLimits/read"}"#,
        ], until: { $0.contains("\"id\":2") && $0.contains("\"id\":3") && $0.hasSuffix("\n") })
        let reading = UsageParser.codex(output)
        return [AccountUsage(id: "codex/" + (home ?? "default"), provider: .codex, name: reading?.email ?? "Codex", plan: reading?.plan ?? "",
                             home: home, windows: reading?.windows ?? [], readAt: reading == nil ? nil : Date())]
    }

    // MARK: Antigravity

    private static func antigravity() async -> [AccountUsage] {
        guard let tool = await Shell.antigravity else { return [] }
        let output = await Shell.capture(tool, ["-p", "/usage", "--output-format", "json"], environment: await Shell.environment(for: .antigravity, home: nil))
        return UsageParser.antigravity(output).map { group in
            let family = group.family.replacingOccurrences(of: " Models", with: "").replacingOccurrences(of: " models", with: "")
            return AccountUsage(id: "antigravity/" + family, provider: .antigravity, name: family, plan: "Antigravity", windows: group.windows, readAt: Date())
        }
    }
}
