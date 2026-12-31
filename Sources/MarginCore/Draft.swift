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

    /// What goes on the clipboard: every flavour, or just the words once the rest was let go.
    public var payload: [[String: Data]] { flavours.isEmpty ? [[Drafts.plainText: Data(text.utf8)]] : flavours }

    /// True when the clipboard gave words, not only a picture or a file.
    public var hasText: Bool { flavours.isEmpty || flavours.contains { $0[Drafts.plainText] != nil } }

    /// The first line that says something.
    public var title: String {
        text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }.map { String($0.prefix(120)) } ?? "Text"
    }
}

public enum Drafts {
    /// How long a draft that was put back stays within reach, in case it landed in the wrong place.
    public static let grace: TimeInterval = 3_600
    /// At most this many drafts wait at once. The oldest gives way to a new one.
    public static let limit = 20
    /// After this long, a draft keeps its words but lets go of the formatting, pictures and files that came with them.
    public static let payloadAge: TimeInterval = 7 * 86_400
    static let plainText = "public.utf8-plain-text"

    public static func tidy(_ drafts: [Draft], now: Date = Date()) -> [Draft] {
        let kept = drafts.filter { now.timeIntervalSince($0.usedAt ?? now) < grace }.compactMap { draft -> Draft? in
            guard now.timeIntervalSince(draft.at) >= payloadAge, !draft.flavours.isEmpty else { return draft }
            // Nothing to keep when there were no words, such as a picture on its own.
            guard draft.hasText else { return nil }
            var light = draft
            light.flavours = []
            return light
        }
        let waiting = kept.filter { $0.usedAt == nil }.sorted { $0.at > $1.at }.prefix(limit)
        let used = kept.filter { $0.usedAt != nil }.sorted { $0.usedAt! > $1.usedAt! }
        return Array(waiting) + used.prefix(max(0, min(2, limit - waiting.count)))
    }

    public enum Cut: Equatable { case park, putBack, nothing }

    /// What to do with what Cut took out of a field. Blank text goes back where it was, as it may be the spaces and lines someone left on purpose.
    public static func judge(text: String?, flavours: [[String: Data]]) -> Cut {
        guard !flavours.isEmpty else { return .nothing }
        if let text, text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .putBack }
        return .park
    }

    /// What the shortcut brings back: the newest one from this app, or else the newest one.
    public static func next(_ drafts: [Draft], app: String?) -> Draft? {
        let waiting = drafts.filter { $0.usedAt == nil }.sorted { $0.at > $1.at }
        return waiting.first { $0.app == app } ?? waiting.first
    }
}
