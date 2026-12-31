import Foundation

/// Seven days by twenty-four hours. Row 6 is today.
public struct WeekGrid: Equatable, Sendable {
    public var cells: [[Double]]

    public init(cells: [[Double]] = Array(repeating: Array(repeating: 0, count: 24), count: 7)) { self.cells = cells }

    public var peak: Double { cells.flatMap { $0 }.max() ?? 0 }
    public var isEmpty: Bool { peak == 0 }
    public func total(day: Int) -> Double { cells[day].reduce(0, +) }

    /// 0 for empty, otherwise 1...4. The square root keeps an ordinary hour visible next to one very busy hour.
    public func level(day: Int, hour: Int, ceiling: Double? = nil) -> Int {
        let value = cells[day][hour], top = ceiling ?? peak
        guard value > 0, top > 0 else { return 0 }
        return min(4, max(1, Int((min(1, value / top).squareRoot() * 4).rounded(.up))))
    }

    public mutating func add(_ amount: Double, at date: Date, now: Date, calendar: Calendar = .current) {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 99
        guard (0..<7).contains(days) else { return }
        cells[6 - days][calendar.component(.hour, from: date)] += amount
    }
}

/// Seconds in front, by day ("2026-12-31"), hour and app.
public struct ActivityLog: Codable, Equatable, Sendable {
    public var days: [String: [Int: [String: Double]]] = [:]
    public static let keepDays = 60

    public init() {}

    public static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    public mutating func record(app: String, seconds: Double, at date: Date, calendar: Calendar = .current) {
        let key = Self.key(date, calendar: calendar)
        if days[key] == nil, let limit = calendar.date(byAdding: .day, value: -Self.keepDays, to: date) {
            let oldest = Self.key(limit, calendar: calendar)
            days = days.filter { $0.key >= oldest }
        }
        days[key, default: [:]][calendar.component(.hour, from: date), default: [:]][app, default: 0] += seconds
    }

    /// Credits the time between two moments, split at each hour so a long stretch lands in the right hours.
    public mutating func record(app: String, from start: Date, to end: Date, calendar: Calendar = .current) {
        var start = start
        while start < end {
            let next = min(end, calendar.dateInterval(of: .hour, for: start)?.end ?? end)
            record(app: app, seconds: next.timeIntervalSince(start), at: start, calendar: calendar)
            start = next
        }
    }

    public func grid(now: Date = Date(), calendar: Calendar = .current) -> WeekGrid {
        var grid = WeekGrid()
        for row in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: row - 6, to: now) else { continue }
            for (hour, apps) in days[Self.key(day, calendar: calendar)] ?? [:] where (0..<24).contains(hour) {
                grid.cells[row][hour] = apps.values.reduce(0, +)
            }
        }
        return grid
    }

    public func topApps(on date: Date = Date(), limit: Int = 3, calendar: Calendar = .current) -> [(app: String, seconds: Double)] {
        var totals: [String: Double] = [:]
        for apps in (days[Self.key(date, calendar: calendar)] ?? [:]).values {
            totals.merge(apps, uniquingKeysWith: +)
        }
        return totals.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(limit).map { ($0.key, $0.value) }
    }
}

/// Counts agent steps per hour from session transcripts, reading only types and timestamps.
/// Transcripts can run to gigabytes, so this works on raw bytes and resumes where it stopped.
public enum TranscriptScan {
    /// Returns counts keyed by UTC hour ("2026-12-31T09") and how many bytes of whole lines were read.
    public static func scan(_ data: Data) -> (hours: [String: Int], consumed: Int) {
        let stamp = Array("\"timestamp\":\"".utf8)
        let kinds = ["\"type\":\"assistant\"", "\"type\":\"response_item\""].map { Array($0.utf8) }
        var counts: [String: Int] = [:]
        var consumed = 0
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            guard let base = raw.baseAddress else { return }
            while consumed < raw.count, let newline = memchr(base + consumed, 0x0A, raw.count - consumed) {
                let line = base + consumed
                let length = UnsafeRawPointer(newline) - line
                consumed += length + 1
                guard kinds.contains(where: { memmem(line, length, $0, $0.count) != nil }),
                      let hit = memmem(line, length, stamp, stamp.count) else { continue }
                let start = UnsafeRawPointer(hit) + stamp.count
                guard start + 13 <= line + length else { continue }
                let hour = String(decoding: UnsafeRawBufferPointer(start: start, count: 13), as: UTF8.self)
                counts[hour, default: 0] += 1
            }
        }
        return (counts, consumed)
    }

    public static func date(hour: String) -> Date? { UsageParser.iso.date(from: hour + ":00:00Z") }

    /// The key `scan` uses for the hour holding `date`.
    public static func hour(of date: Date) -> String { String(UsageParser.iso.string(from: date).prefix(13)) }

    /// Drops hours older than `cutoff`.
    public static func pruned(_ hours: [String: Int], before cutoff: Date) -> [String: Int] {
        let oldest = hour(of: cutoff)
        return hours.filter { $0.key >= oldest }
    }

    /// Reads a transcript from `offset` in fixed chunks. Memory stays near three chunks however large the file or its lines.
    /// Returns the counts and the offset just past the last whole line.
    public static func scan(file url: URL, from offset: Int, chunk: Int = 65_536) -> (hours: [String: Int], offset: Int)? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: UInt64(offset))) != nil else { return nil }
        var lines = Chunks(chunk: chunk)
        while let data = try? handle.read(upToCount: chunk), !data.isEmpty {
            autoreleasepool { lines.feed(data) }
        }
        return (lines.hours, offset + lines.consumed)
    }

    /// Takes a file piece by piece and counts whole lines as they complete.
    /// A line longer than two chunks keeps only its first and last chunk: the type and timestamp sit at either end.
    public struct Chunks {
        public let chunk: Int
        public private(set) var hours: [String: Int] = [:]
        /// Bytes of whole lines seen so far.
        public private(set) var consumed = 0
        public private(set) var peakBuffer = 0
        private var pending = Data()
        private var tail = Data()
        private var overlong = false
        private var lineBytes = 0

        public init(chunk: Int = 65_536) { self.chunk = chunk }

        public mutating func feed(_ data: Data) {
            if overlong {
                guard let newline = data.firstIndex(of: 0x0A) else {
                    lineBytes += data.count
                    tail = Data((tail + data).suffix(chunk))
                    return
                }
                let end = newline - data.startIndex
                tail = Data((tail + data.prefix(end)).suffix(chunk))
                let found = TranscriptScan.scan(pending + tail + Data([0x0A]))
                hours.merge(found.hours, uniquingKeysWith: +)
                consumed += lineBytes + end + 1
                pending = Data(); tail = Data(); overlong = false; lineBytes = 0
                return feed(Data(data.suffix(from: newline + 1)))
            }
            let joined = pending + data
            peakBuffer = max(peakBuffer, joined.count)
            let found = TranscriptScan.scan(joined)
            hours.merge(found.hours, uniquingKeysWith: +)
            consumed += found.consumed
            let rest = joined.count - found.consumed
            if rest <= 2 * chunk {
                pending = Data(joined.suffix(rest))
            } else {
                overlong = true
                lineBytes = rest
                pending = Data(joined.suffix(rest).prefix(chunk))
                tail = Data(joined.suffix(chunk))
            }
        }
    }
}

public enum MeetingLink {
    private static let pattern = try! NSRegularExpression(
        pattern: #"https://(?:[\w.-]+\.)?(?:zoom\.us/(?:j|my|w)/|meet\.google\.com/|teams\.microsoft\.com/|teams\.live\.com/|webex\.com/|whereby\.com/|meet\.jit\.si/|around\.co/|larksuite\.com/)[^\s<>"')]+"#)

    public static func find(in texts: [String?]) -> URL? {
        for case let text? in texts {
            if let match = pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range, in: text) { return URL(string: String(text[range])) }
        }
        return nil
    }
}

public enum Format {
    public static func duration(_ seconds: Double) -> String {
        let minutes = Int(seconds / 60)
        if minutes < 60 { return "\(max(minutes, 0))m" }
        if minutes < 1_440 { return minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m" }
        let hours = minutes / 60
        return hours % 24 == 0 ? "\(hours / 24)d" : "\(hours / 24)d \(hours % 24)h"
    }

    public static func due(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        switch days {
        case ..<0: return "\(-days)d late"
        case 0: return "Today"
        case 1: return "Tomorrow"
        case 2..<7: return date.formatted(.dateTime.weekday(.abbreviated))
        default: return date.formatted(.dateTime.day().month(.abbreviated))
        }
    }
}
