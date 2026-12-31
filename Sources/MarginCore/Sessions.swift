import Foundation

/// One running Claude Code session, as listed by `claude agents --json`.
public struct AgentSession: Equatable, Identifiable, Sendable {
    public var pid: Int32
    public var folder: String
    public var waitingFor: String?
    public var id: Int32 { pid }

    public init(pid: Int32, folder: String, waitingFor: String?) { self.pid = pid; self.folder = folder; self.waitingFor = waitingFor }

    public var name: String { (folder as NSString).lastPathComponent }

    /// Why it stopped, in two or three words.
    public var reason: String {
        waitingFor?.lowercased().contains("permission") == true ? "needs permission" : "needs your answer"
    }

    /// Only the sessions that wait for the user.
    public static func waiting(in output: String) -> [AgentSession] {
        guard let list = jsonArray(in: output) else { return [] }
        return list.compactMap { item in
            guard item["status"] as? String == "waiting", let pid = item["pid"] as? Int, let folder = item["cwd"] as? String else { return nil }
            return AgentSession(pid: Int32(pid), folder: folder, waitingFor: item["waitingFor"] as? String)
        }
    }

    /// The CLI may print log lines before the list, some of them starting with "[" too.
    /// Tries every line that starts with "[" until one begins a valid JSON array.
    static func jsonArray(in output: String) -> [[String: Any]]? {
        let lines = output.split(separator: "\n", omittingEmptySubsequences: false)
        for (index, line) in lines.enumerated() where line.drop(while: { $0 == " " || $0 == "\t" }).hasPrefix("[") {
            let rest = lines[index...].joined(separator: "\n")
            for text in [rest, String(line)] {
                if let list = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [[String: Any]] { return list }
            }
        }
        return nil
    }
}
