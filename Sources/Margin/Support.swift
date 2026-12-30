import AppKit
import MarginCore

/// `MARGIN_DEMO=1` fills the panel with sample data and never touches the user's own. Used for screenshots.
let isDemo = ProcessInfo.processInfo.environment["MARGIN_DEMO"] == "1"

enum Disk {
    static let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("Margin", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        return url
    }()

    static func load<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        guard !isDemo, let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { return nil }
        if let value = try? JSONDecoder().decode(type, from: data) { return value }
        // Never overwrite a file we failed to understand: set it aside first.
        let aside = folder.appendingPathComponent(name + ".unreadable-\(Int(Date().timeIntervalSince1970))")
        try? FileManager.default.moveItem(at: folder.appendingPathComponent(name), to: aside)
        return nil
    }

    static func save<T: Encodable>(_ value: T, _ name: String) {
        guard !isDemo, let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: folder.appendingPathComponent(name), options: .atomic)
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
