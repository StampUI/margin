import Foundation

/// The hairline ring that grows around the menu bar mark in the quarter hour before a meeting.
public enum MeetingArc {
    /// The ring starts this long before a meeting.
    public static let lead: TimeInterval = 15 * 60
    /// It stays closed this long after the start.
    public static let hold: TimeInterval = 2 * 60
    /// How often the ring grows while it shows.
    public static let step: TimeInterval = 30

    public struct Slot: Equatable, Sendable {
        public var start: Date
        public var allDay: Bool
        public init(start: Date, allDay: Bool = false) { self.start = start; self.allDay = allDay }
    }

    public enum Phase: Equatable, Sendable {
        case none
        /// 0 at fifteen minutes before, nearly 1 just before the start.
        case growing(Double)
        /// The meeting has begun: the ring is closed.
        case closed

        /// What `Mark.menuBar(meeting:)` draws: `nil` for no ring, 1 for the closed ring.
        public var progress: Double? {
            switch self {
            case .none: nil
            case .growing(let value): value
            case .closed: 1
            }
        }
    }

    /// The meeting the ring is about: the earliest timed one today that has not been on for longer than `hold`.
    public static func pick(_ slots: [Slot], now: Date, calendar: Calendar = .current) -> Int? {
        slots.indices
            .filter { !slots[$0].allDay && calendar.isDate(slots[$0].start, inSameDayAs: now) && slots[$0].start.addingTimeInterval(hold) > now }
            .min { slots[$0].start < slots[$1].start }
    }

    public static func phase(start: Date, now: Date) -> Phase {
        let wait = start.timeIntervalSince(now)
        if wait > lead || wait <= -hold { return .none }
        if wait <= 0 { return .closed }
        return .growing(min(1, max(0, 1 - wait / lead)))
    }

    public static func phase(_ slots: [Slot], now: Date, calendar: Calendar = .current) -> Phase {
        pick(slots, now: now, calendar: calendar).map { phase(start: slots[$0].start, now: now) } ?? .none
    }

    /// When the mark should be drawn again: at the lead time, every `step` while the ring grows,
    /// exactly at the start, and at the end of the hold. `nil` when nothing is left today.
    public static func nextFire(_ slots: [Slot], now: Date, calendar: Calendar = .current) -> Date? {
        guard let index = pick(slots, now: now, calendar: calendar) else { return nil }
        let start = slots[index].start, opens = start.addingTimeInterval(-lead), ends = start.addingTimeInterval(hold)
        if now < opens { return opens }
        if now < start { return min(now.addingTimeInterval(step), start) }
        return ends
    }
}
