import Foundation

public enum Provider: String, Codable, Sendable, CaseIterable {
    case claude, codex, antigravity

    public var title: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        case .antigravity: "Antigravity"
        }
    }
}

public struct UsageWindow: Codable, Equatable, Sendable {
    public var label: String
    public var used: Double
    public var resetsAt: Date?

    public init(label: String, used: Double, resetsAt: Date?) {
        self.label = label; self.used = min(max(used, 0), 1); self.resetsAt = resetsAt
    }

    /// A window whose reset time has passed is full again, even if we have not re-read it yet.
    public func left(now: Date = Date()) -> Double {
        if let resetsAt, resetsAt <= now { return 1 }
        return 1 - used
    }
}

public struct AccountUsage: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var provider: Provider
    public var name: String
    public var plan: String
    /// CLAUDE_CONFIG_DIR / CODEX_HOME. `nil` means the CLI's own default.
    public var home: String?
    public var windows: [UsageWindow]
    public var readAt: Date?
    /// The CLI answered but could not read this login, usually because its session expired.
    public var signedOut: Bool?

    public init(id: String, provider: Provider, name: String, plan: String, home: String? = nil,
                windows: [UsageWindow] = [], readAt: Date? = nil, signedOut: Bool? = nil) {
        self.id = id; self.provider = provider; self.name = name; self.plan = plan
        self.home = home; self.windows = windows; self.readAt = readAt; self.signedOut = signedOut
    }

    /// Personal mail hosts say nothing, so "alex@gmail.com" reads "alex". A company domain stays.
    public var shortName: String {
        let parts = name.split(separator: "@")
        let personal = ["gmail.com", "icloud.com", "me.com", "outlook.com", "hotmail.com", "yahoo.com", "proton.me"]
        return parts.count == 2 && personal.contains(parts[1].lowercased()) ? String(parts[0]) : name
    }

    /// The window that will stop you first.
    public func tightest(now: Date = Date()) -> UsageWindow? {
        windows.min { $0.left(now: now) < $1.left(now: now) }
    }

    public func left(now: Date = Date()) -> Double? { tightest(now: now)?.left(now: now) }
}

// MARK: - Parsers

/// Every reading comes from the vendor's own CLI. Margin never opens a credential.
public enum UsageParser {
    static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func date(_ value: Any?) -> Date? {
        guard var text = value as? String else { return nil }
        if let dot = text.firstIndex(of: "."), let end = text[dot...].firstIndex(where: { "Z+-".contains($0) }) {
            text.removeSubrange(dot..<end)
        }
        return iso.date(from: text)
    }

    // Claude Code: `.claude.json`, refreshed by `claude -p "/usage"`.

    public struct ClaudeProfile: Equatable {
        public var key: String
        public var email: String
        public var plan: String
    }

    public static func claudeProfile(_ config: Data) -> ClaudeProfile? {
        guard let root = try? JSONSerialization.jsonObject(with: config) as? [String: Any],
              let account = root["oauthAccount"] as? [String: Any],
              let uuid = account["accountUuid"] as? String else { return nil }
        let organization = account["organizationUuid"] as? String ?? ""
        let tier = (account["userRateLimitTier"] as? String ?? account["organizationRateLimitTier"] as? String ?? "")
        let plan: String = switch account["organizationType"] as? String ?? "" {
        case "claude_max": tier.contains("20x") ? "Max 20x" : tier.contains("5x") ? "Max 5x" : "Max"
        case "claude_pro": "Pro"
        case "claude_team": "Team"
        case "claude_enterprise": "Enterprise"
        default: "Claude"
        }
        return ClaudeProfile(key: uuid + "/" + organization, email: account["emailAddress"] as? String ?? "Claude", plan: plan)
    }

    public static func claudeWindows(_ config: Data) -> (windows: [UsageWindow], readAt: Date)? {
        guard let root = try? JSONSerialization.jsonObject(with: config) as? [String: Any],
              let cached = root["cachedUsageUtilization"] as? [String: Any],
              let fetched = cached["fetchedAtMs"] as? Double,
              let usage = cached["utilization"] as? [String: Any] else { return nil }
        // A config that switched accounts can still hold the previous account's reading.
        if let owner = cached["accountUuid"] as? String,
           let current = (root["oauthAccount"] as? [String: Any])?["accountUuid"] as? String, owner != current { return nil }
        let windows = [("five_hour", "5h"), ("seven_day", "Week")].compactMap { key, label -> UsageWindow? in
            guard let entry = usage[key] as? [String: Any], let percent = entry["utilization"] as? Double else { return nil }
            return UsageWindow(label: label, used: percent / 100, resetsAt: date(entry["resets_at"]))
        }
        return windows.isEmpty ? nil : (windows, Date(timeIntervalSince1970: fetched / 1000))
    }

    // Codex: `account/rateLimits/read` and `account/read` over `codex app-server`.

    public static func codex(_ output: String) -> (windows: [UsageWindow], plan: String, email: String?)? {
        var windows: [UsageWindow] = []
        var plan = "", email: String?
        for line in output.split(separator: "\n") {
            guard let message = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let result = message["result"] as? [String: Any] else { continue }
            if let account = result["account"] as? [String: Any] {
                email = account["email"] as? String
                plan = account["planType"] as? String ?? plan
            }
            guard let limits = result["rateLimits"] as? [String: Any] else { continue }
            plan = limits["planType"] as? String ?? plan
            for key in ["primary", "secondary"] {
                guard let entry = limits[key] as? [String: Any], let percent = entry["usedPercent"] as? Double else { continue }
                let reset = (entry["resetsAt"] as? Double).map(Date.init(timeIntervalSince1970:))
                windows.append(UsageWindow(label: label(minutes: entry["windowDurationMins"] as? Double), used: percent / 100, resetsAt: reset))
            }
        }
        return windows.isEmpty ? nil : (windows, plan.capitalized, email)
    }

    static func label(minutes: Double?) -> String {
        guard let minutes else { return "Limit" }
        if minutes == 10_080 { return "Week" }
        return minutes < 1_440 ? "\(Int(minutes / 60))h" : "\(Int(minutes / 1_440))d"
    }

    // Antigravity: `agy -p "/usage" --output-format json`. One reading per model family.

    public static func antigravity(_ output: String) -> [(family: String, windows: [UsageWindow])] {
        guard let start = output.range(of: "{\"")?.lowerBound,
              let root = try? JSONSerialization.jsonObject(with: Data(output[start...].utf8)) as? [String: Any],
              let command = root["command"] as? [String: Any],
              let data = command["data"] as? [String: Any],
              let groups = data["groups"] as? [[String: Any]] else { return [] }
        return groups.compactMap { group in
            let windows = (group["buckets"] as? [[String: Any]] ?? []).compactMap { bucket -> UsageWindow? in
                guard let left = bucket["remaining_fraction"] as? Double else { return nil }
                let name = bucket["window"] as? String ?? ""
                return UsageWindow(label: name == "weekly" ? "Week" : name, used: 1 - left, resetsAt: date(bucket["reset_time"]))
            }
            return windows.isEmpty ? nil : (group["name"] as? String ?? "Models", windows)
        }
    }
}
