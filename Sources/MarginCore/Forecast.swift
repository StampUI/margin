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
}
