import Foundation

/// How much an agent job may do on its own.
public enum AgentAccess: String, CaseIterable, Identifiable, Sendable {
    case read = "Read", edit = "Edit", full = "Full"
    public var id: String { rawValue }
    public var detail: String {
        switch self {
        case .read: "Read only: answers, changes nothing"
        case .edit: "Edit: may change files in the folder"
        case .full: "Full: may run any command, never asks"
        }
    }
    public var symbol: String {
        switch self {
        case .read: "eye"
        case .edit: "pencil"
        case .full: "bolt"
        }
    }
}

/// What Margin hands to Claude Code or Codex. Security relevant: the access level decides what the tool may do unasked.
public enum Runner {
    public static func arguments(for provider: Provider, access: AgentAccess, resume session: String?) -> [String] {
        if provider == .codex {
            // Set as config, not flags, because `resume` accepts only config.
            let sandbox = switch access { case .read: "read-only"; case .edit: "workspace-write"; case .full: "danger-full-access" }
            let options = ["--json", "--skip-git-repo-check", "-c", "sandbox_mode=\"\(sandbox)\"", "-c", "approval_policy=\"never\""]
            return ["exec"] + (session.map { ["resume"] + options + [$0, "-"] } ?? options + ["-"])
        }
        let mode = switch access { case .read: "plan"; case .edit: "acceptEdits"; case .full: "bypassPermissions" }
        return ["-p", "--output-format", "stream-json", "--verbose", "--permission-mode", mode] + (session.map { ["--resume", $0] } ?? [])
    }

    /// Keys that would silently bill an API account or point a tool at another login.
    public static func isStripped(_ key: String) -> Bool {
        key.hasPrefix("CLAUDE") || key.hasPrefix("ANTHROPIC_") || key.hasPrefix("OPENAI_") || key.hasPrefix("CODEX_")
    }

    /// The user's environment for a tool: stripped keys removed, PATH set, and the login folder chosen.
    /// `userHome` replaces HOME, for measurements that must keep tools away from the user's own logins.
    public static func environment(from base: [String: String], path: String, provider: Provider, home: String?, userHome: String? = nil) -> [String: String] {
        var env = base.filter { !isStripped($0.key) }
        env["PATH"] = path
        if let userHome { env["HOME"] = userHome }
        if let home { env[provider == .codex ? "CODEX_HOME" : "CLAUDE_CONFIG_DIR"] = home }
        return env
    }
}

/// A command line tool in a process group of its own, so stopping it also stops whatever it started.
/// Nothing here blocks the Swift concurrency pool: waiting and reading happen on threads of their own.
public final class Subprocess: @unchecked Sendable {
    public let pid: pid_t
    /// Margin's ends of the pipes. `input` and `errors` are nil when not asked for.
    public let input: FileHandle?
    public let output: FileHandle
    public let errors: FileHandle?

    private let lock = NSLock()
    private var status: Int32?
    private var waiters: [CheckedContinuation<Int32, Never>] = []

    public struct LaunchError: Error, CustomStringConvertible {
        public let code: Int32
        public var description: String { String(cString: strerror(code)) }
    }

    private init(pid: pid_t, input: FileHandle?, output: FileHandle, errors: FileHandle?) {
        self.pid = pid; self.input = input; self.output = output; self.errors = errors
    }

    public static func spawn(_ tool: String, _ arguments: [String], environment: [String: String], directory: String?,
                             input wantsInput: Bool = false, errors wantsErrors: Bool = false) throws -> Subprocess {
        var fds: [Int32] = []
        func pipe() throws -> (read: Int32, write: Int32) {
            var ends: [Int32] = [0, 0]
            guard Darwin.pipe(&ends) == 0 else { throw LaunchError(code: errno) }
            for fd in ends { _ = fcntl(fd, F_SETFD, FD_CLOEXEC) }
            fds += ends
            return (ends[0], ends[1])
        }
        defer { for fd in fds { close(fd) } }
        let out = try pipe()
        let stdin = wantsInput ? try pipe() : nil
        let stderr = wantsErrors ? try pipe() : nil

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        if let stdin { posix_spawn_file_actions_adddup2(&actions, stdin.read, 0) } else { posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0) }
        posix_spawn_file_actions_adddup2(&actions, out.write, 1)
        if let stderr { posix_spawn_file_actions_adddup2(&actions, stderr.write, 2) } else { posix_spawn_file_actions_addopen(&actions, 2, "/dev/null", O_WRONLY, 0) }
        if let directory { posix_spawn_file_actions_addchdir_np(&actions, directory) }

        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        // Its own process group; only the three pipes are inherited; signals start from their defaults.
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK))
        posix_spawnattr_setpgroup(&attributes, 0)
        var all = sigset_t(), none = sigset_t()
        sigfillset(&all); sigemptyset(&none)
        posix_spawnattr_setsigdefault(&attributes, &all)
        posix_spawnattr_setsigmask(&attributes, &none)

        let argv = ([tool] + arguments).map { strdup($0) } + [nil]
        let envp = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer { for pointer in argv + envp { free(pointer) } }
        var pid: pid_t = 0
        let result = posix_spawn(&pid, tool, &actions, &attributes, argv, envp)
        guard result == 0 else { throw LaunchError(code: result) }

        // Keep Margin's ends; the child's ends close with `fds`.
        func keep(_ fd: Int32) -> FileHandle { fds.removeAll { $0 == fd }; return FileHandle(fileDescriptor: fd, closeOnDealloc: true) }
        let child = Subprocess(pid: pid, input: stdin.map { keep($0.write) }, output: keep(out.read), errors: stderr.map { keep($0.read) })
        // Without this, writing to a tool that already quit would end Margin too.
        if let input = child.input { _ = fcntl(input.fileDescriptor, F_SETNOSIGPIPE, 1) }
        let thread = Thread { [child] in child.reap() }
        thread.name = "Margin wait \(pid)"
        thread.start()
        return child
    }

    private func reap() {
        var raw: Int32 = 0
        while waitpid(pid, &raw, 0) == -1 && errno == EINTR {}
        // Exit code, or 128 plus the signal that ended it.
        let low = raw & 0x7f, code = low == 0 ? (raw >> 8) & 0xff : 128 + low
        lock.lock()
        status = code
        let waiting = waiters; waiters = []
        lock.unlock()
        for waiter in waiting { waiter.resume(returning: code) }
    }

    public var hasExited: Bool { lock.lock(); defer { lock.unlock() }; return status != nil }

    /// Waits for the tool to end and returns its exit code.
    public func exitCode() async -> Int32 {
        await withCheckedContinuation { continuation in
            lock.lock()
            if let status { lock.unlock(); continuation.resume(returning: status); return }
            waiters.append(continuation)
            lock.unlock()
        }
    }

    /// Sends a signal to the tool and everything it started.
    public func signal(_ signal: Int32) {
        // Once the group is gone the number may belong to someone else, so only the live leader is tried alone.
        if killpg(pid, signal) != 0, !hasExited { kill(pid, signal) }
    }

    /// Asks the group to end, then makes sure it does. Call from a thread that may sleep.
    private func end(grace: TimeInterval) {
        signal(SIGTERM)
        let until = Date().addingTimeInterval(grace)
        while !hasExited && Date() < until { usleep(20_000) }
        signal(SIGKILL)
    }

    /// Reads one handle to its end on a thread of its own. Keeps at most the last `limit` bytes.
    public static func readAll(_ handle: FileHandle, limit: Int = 1 << 20) async -> Data {
        await withCheckedContinuation { continuation in
            let thread = Thread {
                var data = Data(), buffer = [UInt8](repeating: 0, count: 65_536)
                while true {
                    let count = read(handle.fileDescriptor, &buffer, buffer.count)
                    if count < 0 && errno == EINTR { continue }
                    guard count > 0 else { break }
                    data.append(buffer, count: count)
                    if data.count > limit { data = data.suffix(limit) }
                }
                continuation.resume(returning: data)
            }
            thread.name = "Margin read"
            thread.start()
        }
    }

    /// Runs a tool and returns what it printed. Stops early once `done` says the answer is complete.
    /// After `timeout` seconds the whole process group is killed and what arrived so far is returned.
    public static func capture(_ tool: String, _ arguments: [String], environment: [String: String], directory: String? = nil, timeout: TimeInterval = 25,
                               input: [String] = [], until done: (@Sendable (String) -> Bool)? = nil) async -> String {
        guard let child = try? spawn(tool, arguments, environment: environment, directory: directory, input: !input.isEmpty) else { return "" }
        if let pipe = child.input {
            for line in input { try? pipe.write(contentsOf: Data((line + "\n").utf8)) }
        }
        let deadline = Date().addingTimeInterval(timeout)
        let data: Data = await withCheckedContinuation { continuation in
            let thread = Thread { continuation.resume(returning: child.drain(until: deadline, done: done)) }
            thread.name = "Margin capture"
            thread.start()
        }
        return String(decoding: data, as: UTF8.self)
    }

    private func drain(until deadline: Date, done: ((String) -> Bool)?) -> Data {
        var data = Data(), buffer = [UInt8](repeating: 0, count: 65_536), early = false
        let fd = output.fileDescriptor
        while true {
            let left = deadline.timeIntervalSinceNow
            guard left > 0 else { early = true; break }
            var poller = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            let ready = poll(&poller, 1, Int32(min(left * 1000, 60_000)) + 1)
            if ready < 0 && errno == EINTR { continue }
            if ready == 0 { continue }
            let count = read(fd, &buffer, buffer.count)
            if count < 0 && errno == EINTR { continue }
            guard count > 0 else { break }
            data.append(buffer, count: count)
            if let done, done(String(decoding: data, as: UTF8.self)) { early = true; break }
        }
        try? input?.close()
        if early { end(grace: 1) } else {
            // Output closed; give it until the deadline to quit, then end the group.
            while !hasExited && Date() < deadline { usleep(10_000) }
            if !hasExited { end(grace: 1) }
        }
        return data
    }
}
