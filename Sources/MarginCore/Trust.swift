import CryptoKit
import Foundation

/// Something in a folder that can make an agent run commands, and a hash of it. Never its content.
public struct TrustFinding: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable { case hooks, mcp, plugins, commands, settings, unreadable }
    public var file: String
    public var kind: Kind
    public var digest: String
    public var count: Int

    public init(file: String, kind: Kind, digest: String, count: Int = 1) {
        self.file = file; self.kind = kind; self.digest = digest; self.count = count
    }
}

/// A folder the user trusted, and what it held at that moment.
public struct TrustedFolder: Codable, Equatable, Sendable {
    public var path: String
    public var known: [TrustFinding]
    public init(path: String, known: [TrustFinding] = []) { self.path = path; self.known = known }
}

/// What to ask before a job may start.
public struct TrustQuestion: Equatable, Sendable {
    public var folder: String
    public var findings: [TrustFinding]
    /// False when the answer counts for one job only.
    public var remembers: Bool
    public var title: String
    public var reason: String

    public init(folder: String, findings: [TrustFinding], remembers: Bool, title: String, reason: String) {
        self.folder = folder; self.findings = findings; self.remembers = remembers; self.title = title; self.reason = reason
    }
}

/// Permission to start one job in one folder. Only `Trust.check` can make it, so no path to a job can skip the check.
public struct TrustPass: Equatable, Sendable {
    /// The real folder that was checked: symlinks resolved.
    public let folder: String
    fileprivate init(folder: String) { self.folder = folder }
}

public enum TrustCheck: Equatable, Sendable {
    case run(TrustPass), ask(TrustQuestion)
    /// The folder is gone or cannot be opened. Nothing may start.
    case missing
}

/// Whether an agent may start in a folder. Claude Code and Codex skip their own trust question when they run without a
/// terminal, and Claude Code then runs the hooks and MCP servers it finds there. So Margin asks first.
public enum Trust {
    // MARK: Decision

    /// `once` is a yes that counts for the current job only. Anything that cannot be read leads to a question.
    public static func check(_ path: String, trusted: [TrustedFolder], once: TrustedFolder? = nil, home: String) -> TrustCheck {
        guard let folder = canonical(path) else { return .missing }
        let findings = findings(in: folder, home: home)
        if let once, once.path == folder, Set(findings).isSubset(of: once.known) { return .run(TrustPass(folder: folder)) }

        let covering = trusted.filter { covers($0.path, folder) && !isBroad($0.path, home: home) }
        let known = Set(covering.flatMap(\.known).filter { $0.kind != .unreadable })
        let new = findings.filter { !known.contains($0) }
        let broad = isBroad(folder, home: home)
        if !broad, !covering.isEmpty, new.isEmpty { return .run(TrustPass(folder: folder)) }

        let again = covering.contains { $0.path == folder }
        return .ask(TrustQuestion(folder: folder, findings: findings, remembers: !broad && !findings.contains { $0.kind == .unreadable },
                                  title: "Trust \(name(folder))\(again ? " again" : "")?",
                                  reason: reason(new, known: known, folder: folder, again: again, broad: broad)))
    }

    /// The user said yes. Returns the new list, and a one job answer where the folder may not be remembered.
    public static func accept(_ question: TrustQuestion, trusted: [TrustedFolder], home: String) -> (trusted: [TrustedFolder], once: TrustedFolder?) {
        let entry = TrustedFolder(path: question.folder, known: question.findings)
        guard question.remembers, !isBroad(question.folder, home: home), !question.findings.contains(where: { $0.kind == .unreadable }) else { return (trusted, entry) }
        return (trusted.filter { $0.path != entry.path } + [entry], nil)
    }

    // MARK: Paths

    /// The real path of a folder, with symlinks and `..` resolved and the letter case the disk uses. Nil if it cannot be opened.
    public static func canonical(_ path: String) -> String? {
        guard path.hasPrefix("/") else { return nil }
        let fd = open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NONBLOCK)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        guard fcntl(fd, F_GETPATH, &buffer) == 0 else { return nil }
        let real = String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
        return real.hasPrefix("/") ? real : nil
    }

    /// The folder itself or anything below it.
    static func covers(_ parent: String, _ child: String) -> Bool {
        let parent = Array(parent.utf8), child = Array(child.utf8)
        return child == parent || child.starts(with: parent + [UInt8(ascii: "/")])
    }

    /// Folders where anything can land, or that hold everything else. A yes there counts for one job.
    public static func isBroad(_ path: String, home: String) -> Bool {
        let path = path.lowercased(), home = (canonical(home) ?? home).lowercased()
        let temporary = (canonical(NSTemporaryDirectory()) ?? "/private/var/folders").lowercased()
        func holds(_ inner: String) -> Bool { path == "/" || covers(path, inner) }
        if !path.hasPrefix("/") || holds(home) || holds("/private/tmp") || holds("/private/var/tmp") || holds(temporary) { return true }
        if ["desktop", "documents", "downloads", "library", "library/mobile documents", "library/mobile documents/com~apple~clouddocs"].contains(where: { path == "\(home)/\($0)" }) { return true }
        if path == "/users" || path == "/tmp" || path == "/users/shared" || path == "/volumes" { return true }
        // A whole disk.
        return path.hasPrefix("/volumes/") && path.split(separator: "/").count == 2
    }

    /// The folder's name for the question. Characters that could hide or reorder text are left out.
    public static func name(_ path: String) -> String {
        let last = (path as NSString).lastPathComponent
        let clean = String(String.UnicodeScalarView(last.unicodeScalars.filter {
            ![.control, .format, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory)
        }))
        return clean.trimmingCharacters(in: .whitespaces).isEmpty ? "this folder" : clean
    }

    // MARK: What a folder holds

    /// The project files both tools take commands from, for a job in `folder` (a real path).
    ///
    /// `.mcp.json` counts in every folder above too, as Claude Code reads it there. The rest counts up to the root of the git repository.
    /// The user's own settings in the home folder are not the project's.
    static func findings(in folder: String, home: String) -> [TrustFinding] {
        let home = canonical(home) ?? home
        var found: [TrustFinding] = [], above = [folder]
        while let last = above.last, last != "/" { above.append((last as NSString).deletingLastPathComponent) }

        func join(_ place: String, _ name: String) -> String { place == "/" ? "/" + name : place + "/" + name }
        func inspect(_ file: String, _ parse: (Data) -> [(TrustFinding.Kind, Data, Int)]) {
            switch read(file) {
            case .missing: break
            case .unreadable: found.append(TrustFinding(file: file, kind: .unreadable, digest: ""))
            case .data(let data): found += parse(data).map { TrustFinding(file: file, kind: $0.0, digest: digest($0.1), count: $0.2) }
            }
        }

        let root = above.firstIndex { var info = stat(); return lstat(join($0, ".git"), &info) == 0 }
        for place in above[...(root ?? 0)] where place != home {
            inspect(join(place, ".claude/settings.json"), settings)
            inspect(join(place, ".claude/settings.local.json"), settings)
            inspect(join(place, ".codex/config.toml"), codex)
            inspect(join(place, ".codex/hooks.json")) { [(.hooks, $0, 1)] }
            let rules = join(place, ".codex/rules")
            switch list(rules) {
            case nil: found.append(TrustFinding(file: rules, kind: .unreadable, digest: ""))
            case let names?: for name in names where name.hasSuffix(".rules") { inspect(join(rules, name)) { [(.settings, $0, 1)] } }
            }
        }
        // In a worktree Claude Code also takes the local settings of the main checkout.
        if let root, let main = mainCheckout(above[root]), main != above[root], main != home {
            inspect(join(main, ".claude/settings.local.json"), settings)
        }
        for place in above { inspect(join(place, ".mcp.json"), servers) }
        return found
    }

    private static func servers(_ data: Data) -> [(TrustFinding.Kind, Data, Int)] {
        guard let root = object(data) else { return [(.mcp, data, 2)] }
        let list = root["mcpServers"] as? [String: Any] ?? root
        return list.isEmpty ? [] : [(.mcp, data, list.count)]
    }

    private static let commandKeys: Set = ["apiKeyHelper", "awsAuthRefresh", "awsCredentialExport", "gcpAuthRefresh", "otelHeadersHelper", "statusLine", "fileSuggestion"]

    private static func settings(_ data: Data) -> [(TrustFinding.Kind, Data, Int)] {
        guard var root = object(data) else { return [(.settings, data, 1)] }
        // Claude Code adds to these lists each time the user allows a command. They start nothing on their own.
        if var permissions = root["permissions"] as? [String: Any] {
            for key in ["allow", "deny", "ask"] { permissions[key] = nil }
            root["permissions"] = permissions.isEmpty ? nil : permissions
        }
        var parts: [TrustFinding.Kind: [String: Any]] = [:]
        for (key, value) in root {
            if (value as? [String: Any])?.isEmpty == true || (value as? [Any])?.isEmpty == true { continue }
            let kind: TrustFinding.Kind = switch key {
            case "hooks": .hooks
            case "mcpServers": .mcp
            case "enabledPlugins", "extraKnownMarketplaces": .plugins
            case _ where commandKeys.contains(key): .commands
            default: .settings
            }
            parts[kind, default: [:]][key] = value
        }
        return TrustFinding.Kind.allCases.compactMap { kind in
            guard let part = parts[kind] else { return nil }
            guard let bytes = try? JSONSerialization.data(withJSONObject: part, options: [.sortedKeys]) else { return (kind, data, 1) }
            return (kind, bytes, kind == .mcp ? (part["mcpServers"] as? [String: Any])?.count ?? 1 : 1)
        }
    }

    /// Nil when the file is not plain JSON, or when a key comes twice: readers disagree on which one wins, so the whole file is hashed.
    private static func object(_ data: Data) -> [String: Any]? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        func keys(_ value: Any) -> Int {
            if let object = value as? [String: Any] { return object.count + object.values.reduce(0) { $0 + keys($1) } }
            return (value as? [Any])?.reduce(0) { $0 + keys($1) } ?? 0
        }
        var colons = 0, quoted = false, escaped = false
        for byte in data {
            if escaped { escaped = false } else if quoted, byte == UInt8(ascii: "\\") { escaped = true }
            else if byte == UInt8(ascii: "\"") { quoted.toggle() } else if !quoted, byte == UInt8(ascii: ":") { colons += 1 }
        }
        return colons == keys(root) ? root : nil
    }

    /// Sorts the lines of a config.toml by table. Every line lands somewhere, so no change goes unseen.
    private static func codex(_ data: Data) -> [(TrustFinding.Kind, Data, Int)] {
        var parts: [TrustFinding.Kind: String] = [:], servers = Set<Substring>(), table = TrustFinding.Kind.settings
        for raw in String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            func kind(_ text: Substring) -> TrustFinding.Kind { text.hasPrefix("mcp_servers") ? .mcp : text.hasPrefix("hooks") ? .hooks : .settings }
            var target = table
            if line.hasPrefix("[") {
                let header = line.drop { "[ \t".contains($0) }
                table = kind(header); target = table
                if table == .mcp { servers.insert(header.prefix { $0 != "]" }.split(separator: ".").dropFirst().first ?? "") }
            } else if table == .settings { target = kind(line[...]) }
            parts[target, default: ""] += line + "\n"
        }
        return TrustFinding.Kind.allCases.compactMap { kind in parts[kind].map { (kind, Data($0.utf8), kind == .mcp ? max(1, servers.count) : 1) } }
    }

    /// A worktree's `.git` is a file that points into the main checkout.
    private static func mainCheckout(_ root: String) -> String? {
        func text(_ path: String) -> String? {
            guard case .data(let data) = read(path) else { return nil }
            return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func resolve(_ path: String, from base: String) -> String { path.hasPrefix("/") ? path : base + "/" + path }
        guard let link = text(root + "/.git"), link.hasPrefix("gitdir:") else { return nil }
        let git = resolve(link.dropFirst(7).trimmingCharacters(in: .whitespaces), from: root)
        guard let common = text(git + "/commondir"), let shared = canonical(resolve(common, from: git)) else { return nil }
        return (shared as NSString).deletingLastPathComponent
    }

    // MARK: Reading

    private enum Content { case missing, unreadable, data(Data) }

    /// Reads a small regular file. Never waits on a pipe or a device put there under a file's name.
    private static func read(_ path: String) -> Content {
        let fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { return errno == ENOENT || errno == ENOTDIR ? .missing : .unreadable }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0 else { return .unreadable }
        // A folder under that name: neither tool reads it as a file.
        if info.st_mode & S_IFMT == S_IFDIR { return .missing }
        guard info.st_mode & S_IFMT == S_IFREG, info.st_size <= 4 << 20 else { return .unreadable }
        var data = Data(), buffer = [UInt8](repeating: 0, count: 65_536)
        while true {
            let count = Darwin.read(fd, &buffer, buffer.count)
            if count < 0 && errno == EINTR { continue }
            guard count >= 0, data.count <= 4 << 20 else { return .unreadable }
            if count == 0 { return .data(data) }
            data.append(buffer, count: count)
        }
    }

    /// Sorted names in a folder, empty when there is none, nil when it cannot be read.
    private static func list(_ path: String) -> [String]? {
        guard let folder = opendir(path) else { return errno == ENOENT || errno == ENOTDIR ? [] : nil }
        closedir(folder)
        return (try? FileManager.default.contentsOfDirectory(atPath: path))?.sorted()
    }

    private static func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

    // MARK: Words

    private static func reason(_ new: [TrustFinding], known: Set<TrustFinding>, folder: String, again: Bool, broad: Bool) -> String {
        var parts = ["Files in this folder can make the agent run commands."]
        // Settings with nothing special in them are named only when they are all there is.
        let readable = new.filter { $0.kind != .unreadable }
        let named = readable.contains { $0.kind != .settings } ? readable.filter { $0.kind != .settings } : readable
        let changed = named.filter { one in known.contains { $0.file == one.file && $0.kind == one.kind } }
        let added = named.filter { !changed.contains($0) }
        if !added.isEmpty {
            let own = added.contains { covers(folder, $0.file) }
            parts.append("\(own ? "It" : "A folder above it") \(again ? "now has" : "has") \(words(added, article: true)).")
        }
        if !changed.isEmpty { parts.append("Its \(words(changed, article: false)) changed.") }
        if new.contains(where: { $0.kind == .unreadable }) { parts.append("Margin could not read some of them.") }
        if broad { parts.append("Margin asks every time here.") }
        return parts.joined(separator: " ")
    }

    private static func words(_ findings: [TrustFinding], article: Bool) -> String {
        let list = TrustFinding.Kind.allCases.compactMap { kind -> String? in
            let same = findings.filter { $0.kind == kind }
            guard !same.isEmpty else { return nil }
            return switch kind {
            case .hooks: "hooks"
            case .mcp: same.reduce(0) { $0 + $1.count } > 1 ? "MCP servers" : article ? "an MCP server" : "MCP server"
            case .plugins: "plugins"
            case .commands: "helper commands"
            case .settings: "agent settings"
            case .unreadable: nil
            }
        }
        return list.count < 2 ? list.joined() : list.dropLast().joined(separator: ", ") + " and " + list[list.count - 1]
    }
}
