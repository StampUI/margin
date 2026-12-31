import XCTest
@testable import MarginCore

final class ActivityTests: MarginTestCase {
    func testOnlyCallAppsCountAsACall() {
        XCTAssertTrue(CallApps.inCall(microphone: ["com.google.Chrome.helper"]))
        XCTAssertTrue(CallApps.inCall(microphone: ["com.apple.CoreSpeech", "us.zoom.xos"]))
        XCTAssertFalse(CallApps.inCall(microphone: ["com.apple.VoiceMemos", "com.apple.CoreSpeech"]))
        XCTAssertFalse(CallApps.inCall(microphone: []))
    }

    func testActivity() {
        var log = ActivityLog()
        log.record(app: "a", seconds: 60, at: now, calendar: calendar)
        log.record(app: "b", seconds: 120, at: now, calendar: calendar)
        let grid = log.grid(now: now, calendar: calendar)
        XCTAssertEqual(grid.cells[6][10], 180)
        XCTAssertEqual(grid.level(day: 6, hour: 10), 4)
        XCTAssertEqual(grid.level(day: 0, hour: 0), 0)
        XCTAssertEqual(log.topApps(on: now, calendar: calendar).map(\.app), ["b", "a"])
    }

    func testScreenHistoryFillsOnlyBeforeFirstCount() {
        let power = """
        2026-12-30 20:30:00 +0000 Notification        \tDisplay is turned on
        2026-12-30 22:15:00 +0000 Notification        \tDisplay is turned off
        2026-12-31 08:00:00 +0000 Notification        \tDisplay is turned on
        """
        let history = ScreenHistory.grid(from: power, now: now, calendar: calendar)
        XCTAssertEqual(history.cells[5][20...22].map { $0 }, [1_800, 3_600, 900])
        XCTAssertEqual(history.cells[6][8...10].map { $0 }, [3_600, 3_600, 0])
        var log = ActivityLog()
        log.record(app: "a", seconds: 60, at: calendar.date(byAdding: .hour, value: -2, to: now)!, calendar: calendar)
        let merged = log.grid(filling: history, now: now, calendar: calendar)
        XCTAssertEqual(merged.cells[5][21], 3_600)
        XCTAssertEqual(merged.cells[6][9], 0)
    }

    func testWorkPatternStaysInRangeAndMoves() {
        for pattern in WorkPattern.allCases {
            let frames = stride(from: 0.0, to: 5, by: 1 / 30).map { time in (0..<9).map { pattern.light(dot: $0, time: time) } }
            XCTAssertTrue(frames.joined().allSatisfy { (0...1).contains($0) }, "\(pattern)")
            XCTAssertGreaterThan(frames.joined().max()!, 0.8, "\(pattern)")
            XCTAssertGreaterThan(Set(frames.map { $0.map { Int($0 * 10) } }).count, 6, "\(pattern)")
        }
        XCTAssertEqual(WorkPattern(status: "Running npm test"), .run)
        XCTAssertEqual(WorkPattern(status: "Using search"), .start)
    }

    func testTranscriptScan() {
        let data = Data("""
        {"type":"assistant","timestamp":"2026-12-31T09:12:00.000Z"}
        {"type":"mode","timestamp":"2026-12-31T09:13:00.000Z"}
        {"type":"assistant","timestamp":"2026-12-31T09:59:00.000Z"}
        """.utf8)
        let whole = TranscriptScan.scan(data + Data("\n".utf8))
        XCTAssertEqual(whole.hours, ["2026-12-31T09": 2])
        // An unfinished last line is left for the next pass.
        XCTAssertEqual(TranscriptScan.scan(data).hours, ["2026-12-31T09": 1])
        XCTAssertLessThan(TranscriptScan.scan(data).consumed, data.count)
    }

    func testChunkedTranscriptScanMatchesWholeScan() throws {
        var text = ""
        for index in 0..<4_000 {
            let hour = String(format: "%02d", index % 24)
            text += #"{"type":"assistant","message":{"content":"\#(String(repeating: "x", count: index % 90))"},"timestamp":"2026-12-30T\#(hour):00:00.000Z"}"# + "\n"
            if index % 3 == 0 { text += #"{"type":"user","timestamp":"2026-12-30T01:00:00.000Z"}"# + "\n" }
        }
        // One line far longer than two chunks, with its type and timestamp at the end as Claude Code writes them.
        text += #"{"message":""# + String(repeating: "y", count: 300_000) + #"","type":"assistant","timestamp":"2026-12-31T09:30:00.000Z"}"# + "\n"
        text += #"{"type":"assistant","timestamp":"2026-12-31T09:31:00.000Z"}"# + "\n" + #"{"type":"assistant","times"#
        let data = Data(text.utf8)
        XCTAssertGreaterThan(data.count, 4 * 65_536)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("margin-scan-\(UUID().uuidString).jsonl")
        try data.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let whole = TranscriptScan.scan(data)
        let chunked = try XCTUnwrap(TranscriptScan.scan(file: url, from: 0))
        XCTAssertEqual(chunked.hours, whole.hours)
        XCTAssertEqual(chunked.offset, whole.consumed)
        XCTAssertEqual(chunked.hours["2026-12-31T09"], 2)
        XCTAssertLessThan(chunked.offset, data.count, "The unfinished last line waits for the next pass")

        // Resuming from the middle finds the rest.
        let half = try XCTUnwrap(TranscriptScan.scan(file: url, from: chunked.offset))
        XCTAssertEqual(half.offset, chunked.offset)
        XCTAssertEqual(half.hours, [:])

        // Memory stays bounded: never more than three chunks held at once.
        var lines = TranscriptScan.Chunks(chunk: 65_536)
        var offset = 0
        while offset < data.count { lines.feed(data.subdata(in: offset..<min(data.count, offset + 65_536))); offset += 65_536 }
        XCTAssertLessThanOrEqual(lines.peakBuffer, 3 * 65_536)
        XCTAssertEqual(lines.hours, whole.hours)
    }

    func testOldTranscriptHoursAreDropped() {
        let hours = ["2026-12-20T09": 4, "2026-12-24T10": 2, "2026-12-24T09": 1, "2026-12-31T09": 3]
        let cutoff = calendar.date(byAdding: .day, value: -7, to: now)!
        XCTAssertEqual(TranscriptScan.pruned(hours, before: cutoff), ["2026-12-24T10": 2, "2026-12-31T09": 3])
        XCTAssertEqual(TranscriptScan.hour(of: now), "2026-12-31T10")
    }

    func testLongStretchIsSplitByHour() {
        var log = ActivityLog()
        let start = now.addingTimeInterval(-90 * 60 - 600)
        log.record(app: "a", from: start, to: now, calendar: calendar)
        let grid = log.grid(now: now, calendar: calendar)
        XCTAssertEqual(grid.cells[6][8], 2_400)
        XCTAssertEqual(grid.cells[6][9], 3_600)
        XCTAssertEqual(grid.cells[6][10], 0)
        XCTAssertEqual(grid.total(day: 6), 6_000)
    }

    func testAgentStreams() {
        XCTAssertEqual(AgentStream.parse(#"{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Edit","input":{"file_path":"/a/b.swift"}}]}}"#, provider: .claude), [.status("Editing b.swift")])
        XCTAssertEqual(AgentStream.parse(#"{"type":"assistant","parent_tool_use_id":"x","message":{"content":[{"type":"text"}]}}"#, provider: .claude), [])
        XCTAssertEqual(AgentStream.parse(#"{"type":"result","is_error":false,"result":"ok"}"#, provider: .claude), [.finished(text: "ok", ok: true)])
        XCTAssertEqual(AgentStream.parse(#"{"type":"item.started","item":{"type":"command_execution","command":"/bin/zsh -lc 'npm test'"}}"#, provider: .codex), [.status("Running npm test")])
        XCTAssertEqual(AgentStream.codexMessage(#"{"type":"item.completed","item":{"type":"agent_message","text":"ok"}}"#), "ok")
        XCTAssertEqual(AgentStream.parse("not json", provider: .claude), [])
    }

    func testMeetingLinkAndFormat() {
        XCTAssertEqual(MeetingLink.find(in: [nil, "Join: https://us02web.zoom.us/j/123?pwd=x now"])?.absoluteString, "https://us02web.zoom.us/j/123?pwd=x")
        XCTAssertNil(MeetingLink.find(in: ["https://example.com"]))
        XCTAssertEqual(Format.duration(3_720), "1h 2m")
        XCTAssertEqual(Format.duration(90_000), "1d 1h")
        XCTAssertEqual(Format.due(day(-2), now: now, calendar: calendar), "2d late")
    }
}
