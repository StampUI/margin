import Foundation

/// Text taken out of a field so something else can be typed first.
public struct Draft: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID()
    public var text: String
    /// Every flavour the app gave, so mentions and formatting survive the round trip.
    public var flavours: [[String: Data]]
    /// Bundle identifier of the app it came from.
    public var app: String?
    public var at: Date
    public var usedAt: Date?

    public init(text: String, flavours: [[String: Data]], app: String?, at: Date = Date()) {
        self.text = text; self.flavours = flavours; self.app = app; self.at = at
    }

    /// The first line that says something.
    public var title: String {
        text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }.map { String($0.prefix(120)) } ?? "Text"
    }
}

public enum Drafts {
    /// How long a draft that was put back stays within reach, in case it landed in the wrong place.
    public static let grace: TimeInterval = 3_600
    static let limit = 20

    public static func tidy(_ drafts: [Draft], now: Date = Date()) -> [Draft] {
        let kept = drafts.filter { now.timeIntervalSince($0.usedAt ?? now) < grace }
        // Never drop text nobody used: only the ones already put back give way.
        let waiting = kept.filter { $0.usedAt == nil }, used = kept.filter { $0.usedAt != nil }
        return waiting.sorted { $0.at > $1.at } + used.sorted { $0.usedAt! > $1.usedAt! }.prefix(max(0, min(2, limit - waiting.count)))
    }

    /// What the shortcut brings back: the newest one from this app, or else the newest one.
    public static func next(_ drafts: [Draft], app: String?) -> Draft? {
        let waiting = drafts.filter { $0.usedAt == nil }.sorted { $0.at > $1.at }
        return waiting.first { $0.app == app } ?? waiting.first
    }
}
