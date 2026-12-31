import Foundation

/// Tells when a short quota window will run out at the pace of the last hour or so.
public enum Forecast {
    public struct Sample: Equatable, Sendable {
        public var at: Date
        public var used: Double
        public var resetsAt: Date?
        public init(at: Date, used: Double, resetsAt: Date?) { self.at = at; self.used = used; self.resetsAt = resetsAt }
    }

    /// `nil` unless the pace is clear and the quota ends well before it resets. A wrong time is worse than none.
    public static func runsOut(_ samples: [Sample], now: Date = Date()) -> Date? {
        guard let last = samples.last, let reset = last.resetsAt, reset > now else { return nil }
        let recent = samples.filter { now.timeIntervalSince($0.at) < 5_400 && abs(($0.resetsAt ?? .distantPast).timeIntervalSince(reset)) < 300 }
        guard recent.count >= 3, let first = recent.first else { return nil }
        let span = last.at.timeIntervalSince(first.at), rise = last.used - first.used
        guard span >= 1_500, rise >= 0.08 else { return nil }
        let end = last.at.addingTimeInterval((1 - last.used) / (rise / span))
        guard end > now, end < reset.addingTimeInterval(-600), end.timeIntervalSince(now) < 3 * 3_600 else { return nil }
        return end
    }

    /// How long a window lasts, read from its label: "5h", "Week", "7d", "Day", "24h". `nil` when the label says nothing.
    public static func length(_ label: String) -> TimeInterval? {
        let text = label.lowercased().trimmingCharacters(in: .whitespaces)
        switch text {
        case "week", "weekly": return 7 * 86_400
        case "day", "daily": return 86_400
        default: break
        }
        guard let unit = text.last, let count = Double(text.dropLast()), count > 0 else { return nil }
        switch unit {
        case "h": return count * 3_600
        case "d": return count * 86_400
        case "m": return count * 60
        default: return nil
        }
    }

    /// The share of the window that has passed: where "used" would sit if it were spread evenly. `nil` when unknown.
    public static func pace(_ window: UsageWindow, now: Date = Date()) -> Double? {
        guard let length = length(window.label), let reset = window.resetsAt, reset >= now else { return nil }
        return min(1, max(0, 1 - reset.timeIntervalSince(now) / length))
    }

    /// For windows of a day or more: when the quota ends at the pace of the window so far, if that is before it resets.
    /// Short windows move too fast for an average and use `runsOut(_:now:)` on recent readings instead.
    public static func runsOut(_ window: UsageWindow, now: Date = Date()) -> Date? {
        guard let length = length(window.label), length >= 86_400, let reset = window.resetsAt, let pace = pace(window, now: now) else { return nil }
        // Too early in the window (under a fifth of it), or too little used, to tell.
        guard pace >= 0.2, window.used >= 0.1, window.used > pace, window.used < 1 else { return nil }
        let elapsed = pace * length, rate = window.used / elapsed
        let end = now.addingTimeInterval((1 - window.used) / rate)
        return end < reset.addingTimeInterval(-3_600) ? end : nil
    }
}
