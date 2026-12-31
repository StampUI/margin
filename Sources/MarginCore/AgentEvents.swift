import Foundation

public enum AgentEvent: Equatable, Sendable {
    case session(String)
    case status(String)
    case finished(text: String, ok: Bool)
}

/// Reduces a CLI's JSON event stream to the one thing worth showing: what it is doing right now.
public enum AgentStream {
    public static func parse(_ line: String, provider: Provider) -> [AgentEvent] {
        guard let event = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else { return [] }
        return provider == .codex ? codex(event) : claude(event)
    }

    private static func claude(_ event: [String: Any]) -> [AgentEvent] {
        // Subagent chatter would make the status flicker between unrelated jobs.
        if event["parent_tool_use_id"] is String { return [] }
        switch event["type"] as? String {
        case "system":
            guard event["subtype"] as? String == "init", let id = event["session_id"] as? String else { return [] }
            return [.session(id), .status("Thinking")]
        case "assistant":
            let blocks = (event["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            return blocks.compactMap { block in
                switch block["type"] as? String {
                case "thinking": .status("Thinking")
                case "text": .status("Writing")
                case "tool_use": .status(describe(block["name"] as? String ?? "", block["input"] as? [String: Any] ?? [:]))
                default: nil
                }
            }
        case "user": return [.status("Thinking")]
        case "result":
            let failed = event["is_error"] as? Bool ?? false
            let errors = (event["errors"] as? [String])?.joined(separator: "\n")
            return [.finished(text: event["result"] as? String ?? errors ?? (failed ? "Stopped early" : "Done"), ok: !failed)]
        default: return []
        }
    }

    private static func describe(_ tool: String, _ input: [String: Any]) -> String {
        let file = (input["file_path"] as? String ?? input["path"] as? String).map { ($0 as NSString).lastPathComponent }
        switch tool {
        case "Bash": return "Running " + short(input["command"] as? String ?? "a command")
        case "Edit", "Write", "MultiEdit", "NotebookEdit": return "Editing " + (file ?? "files")
        case "Read": return "Reading " + (file ?? "files")
        case "Grep", "Glob": return "Searching " + short(input["pattern"] as? String ?? "")
        case "WebSearch", "WebFetch": return "Browsing the web"
        case "Task", "Agent": return "Delegating"
        case "TodoWrite", "TaskCreate", "TaskUpdate": return "Planning"
        default: return "Using " + (tool.components(separatedBy: "__").last ?? tool)
        }
    }

    private static func codex(_ event: [String: Any]) -> [AgentEvent] {
        let item = event["item"] as? [String: Any] ?? [:]
        switch event["type"] as? String {
        case "thread.started": return (event["thread_id"] as? String).map { [.session($0)] } ?? []
        case "turn.started": return [.status("Thinking")]
        case "item.started", "item.completed":
            switch item["type"] as? String {
            case "command_execution":
                guard event["type"] as? String == "item.started" else { return [.status("Thinking")] }
                var command = item["command"] as? String ?? "a command"
                if let shell = command.range(of: " -lc ") { command = String(command[shell.upperBound...]) }
                return [.status("Running " + short(command.trimmingCharacters(in: CharacterSet(charactersIn: "'\""))))]
            case "file_change":
                let path = ((item["changes"] as? [[String: Any]])?.first?["path"] as? String).map { ($0 as NSString).lastPathComponent }
                return [.status("Editing " + (path ?? "files"))]
            case "web_search": return [.status("Browsing the web")]
            case "reasoning": return [.status("Thinking")]
            case "agent_message": return [.status("Writing")]
            default: return []
            }
        case "turn.failed":
            return [.finished(text: (event["error"] as? [String: Any])?["message"] as? String ?? "Stopped early", ok: false)]
        default: return []
        }
    }

    /// Codex sends its answer as an ordinary message, then ends the turn. The caller keeps the last one.
    public static func codexMessage(_ line: String) -> String? {
        guard let event = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
              event["type"] as? String == "item.completed",
              let item = event["item"] as? [String: Any], item["type"] as? String == "agent_message" else { return nil }
        return item["text"] as? String
    }

    /// Failures that belong to the account, not the job. Another account can simply try again.
    public static func isAccountProblem(_ text: String) -> Bool {
        let text = text.lowercased()
        return ["failed to authenticate", "not logged in", "please run /login", "oauth", "hit your", "usage limit", "limit reached"].contains { text.contains($0) }
    }

    /// The answer as styled text. Its words come from the repository and the web as much as from the user, so a link
    /// may only open a web page: `file:`, app schemes and the like stay plain text instead of something a click runs.
    public static func answer(_ text: String) -> AttributedString {
        guard var rich = try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) else { return AttributedString(text) }
        let unsafe = rich.runs.compactMap { run in run.link.flatMap { ["http", "https"].contains($0.scheme?.lowercased() ?? "") ? nil : run.range } }
        for range in unsafe { rich[range].link = nil }
        return rich
    }

    public static func short(_ text: String, limit: Int = 42) -> String {
        let line = text.split(separator: "\n").first.map(String.init) ?? text
        return line.count > limit ? line.prefix(limit - 1).trimmingCharacters(in: .whitespaces) + "…" : line
    }
}
