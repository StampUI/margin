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
