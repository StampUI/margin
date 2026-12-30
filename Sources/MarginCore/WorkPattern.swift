import Foundation

/// How a 3 by 3 grid of dots moves while an agent works. Each kind of work has its own motion.
public enum WorkPattern: CaseIterable, Sendable {
    case think, read, run, write, start

    public init(status: String) {
        switch status.split(separator: " ").first.map(String.init) ?? "" {
        case "Thinking", "Planning": self = .think
        case "Reading", "Searching", "Browsing": self = .read
        case "Running": self = .run
        case "Editing", "Writing": self = .write
        default: self = .start
        }
    }

    /// Clockwise around the rim, from the top left.
    private static let rim = [0, 1, 2, 5, 8, 7, 6, 3]

    /// Brightness of one dot, 0...1, at `time` seconds. Dots count in reading order.
    public func light(dot: Int, time: Double) -> Double {
        let row = Double(dot / 3), column = Double(dot % 3)
        func cycle(_ period: Double) -> Double { (time / period).truncatingRemainder(dividingBy: 1) }
        func near(_ distance: Double, _ width: Double) -> Double { max(0, 1 - abs(distance) / width) }
        switch self {
        case .think:
            // A comet with a fading tail, around a softly breathing centre.
            guard let place = Self.rim.firstIndex(of: dot) else { return 0.25 + 0.2 * sin(cycle(2.2) * 2 * .pi) }
            let behind = (cycle(1.1) * 8 - Double(place) + 8).truncatingRemainder(dividingBy: 8)
            return pow(max(0, 1 - behind / 5.5), 1.6)
        case .read:
            // A column of light, there and back.
            let phase = cycle(1.3) * 2
            return near(column - (phase < 1 ? phase : 2 - phase) * 2, 1.15)
        case .run:
            // A diagonal wave climbing from the bottom left.
            let along = column + (2 - row)
            return pow((sin((cycle(0.9) - along / 6) * 2 * .pi) + 1) / 2, 2)
        case .write:
            // Filled in one by one, then wiped.
            let head = cycle(1.4) * 13
            if head > 11 { return max(0, 1 - (head - 11) / 1.5) }
            return min(1, max(0, head - Double(dot)))
        case .start:
            // A ripple from the centre.
            let distance = max(abs(row - 1), abs(column - 1)) + (row != 1 && column != 1 ? 0.4 : 0)
            return near(distance - cycle(1.2) * 2.6, 0.9)
        }
    }
}
