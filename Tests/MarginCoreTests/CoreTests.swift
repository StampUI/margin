import XCTest
@testable import MarginCore

final class CoreTests: XCTestCase {
    var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c
    }()
    // Thursday
    let now = ISO8601DateFormatter().date(from: "2026-12-31T10:00:00Z")!
    func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))! }
    func add(_ text: String) -> QuickAdd? { QuickAdd.parse(text, now: now, calendar: calendar) }

    func testQuickAdd() {
        XCTAssertEqual(add("Acme logo"), QuickAdd(title: "Acme logo", steps: [], due: nil))
        XCTAssertEqual(add("Studio site: logo, brand kit friday"), QuickAdd(title: "Studio site", steps: ["logo", "brand kit"], due: day(1)))
        XCTAssertEqual(add("Studio > logo, web"), QuickAdd(title: "Studio", steps: ["logo", "web"], due: nil))
        XCTAssertEqual(add("Call at 9:30 tomorrow"), QuickAdd(title: "Call at 9:30", steps: [], due: day(1)))
        XCTAssertEqual(add("Renew domain in 2 weeks")?.due, day(14))
        XCTAssertEqual(add("Vergi 3 gün sonra"), QuickAdd(title: "Vergi", steps: [], due: day(3)))
        XCTAssertEqual(add("Rapor yarın")?.due, day(1))
        XCTAssertEqual(add("Review thursday")?.due, day(7))
        XCTAssertEqual(add("Friday"), QuickAdd(title: "Friday", steps: [], due: nil))
        XCTAssertNil(add("   "))
    }

    func testOrderLiftsUrgentThenOneForgotten() {
        let tasks = [
            TaskItem(title: "fresh", createdAt: day(-1)),
            TaskItem(title: "old", createdAt: day(-10)),
            TaskItem(title: "oldest", createdAt: day(-30)),
            TaskItem(title: "late", due: day(-1), createdAt: day(-3)),
            TaskItem(title: "today", due: day(0), createdAt: day(-3)),
            TaskItem(title: "done", createdAt: day(-90), doneAt: now),
        ]
        XCTAssertEqual(TaskOrder.arrange(tasks, now: now, calendar: calendar).map(\.title), ["late", "today", "oldest", "fresh", "old"])
    }

    func testClaudeUsage() throws {
        let json = Data(#"""
        {"oauthAccount":{"accountUuid":"a","organizationUuid":"o","emailAddress":"x@y.z","organizationType":"claude_max","userRateLimitTier":"default_claude_max_20x"},
         "cachedUsageUtilization":{"fetchedAtMs":1798664566108,"accountUuid":"a","utilization":{"five_hour":{"utilization":2,"resets_at":"2026-12-31T11:30:00.123+00:00"},"seven_day":{"utilization":39,"resets_at":null}}}}
        """#.utf8)
        XCTAssertEqual(UsageParser.claudeProfile(json)?.plan, "Max 20x")
        let windows = try XCTUnwrap(UsageParser.claudeWindows(json)).windows
        XCTAssertEqual(windows.map(\.label), ["5h", "Week"])
        XCTAssertNotNil(windows[0].resetsAt)
        let account = AccountUsage(id: "1", provider: .claude, name: "x", plan: "", windows: windows)
        XCTAssertEqual(account.tightest(now: now)?.label, "Week")

        let switched = Data(#"{"oauthAccount":{"accountUuid":"b"},"cachedUsageUtilization":{"fetchedAtMs":1,"accountUuid":"a","utilization":{"five_hour":{"utilization":2}}}}"#.utf8)
        XCTAssertNil(UsageParser.claudeWindows(switched))
    }

    func testPassedResetCountsAsFull() {
        XCTAssertEqual(UsageWindow(label: "5h", used: 1, resetsAt: day(-1)).left(now: now), 1)
        XCTAssertEqual(UsageWindow(label: "5h", used: 1, resetsAt: day(1)).left(now: now), 0)
    }

    func testShortNameAndAccountProblems() {
        XCTAssertEqual(AccountUsage(id: "", provider: .claude, name: "alex@gmail.com", plan: "").shortName, "alex")
        XCTAssertEqual(AccountUsage(id: "", provider: .claude, name: "alex@northwind.co", plan: "").shortName, "alex@northwind.co")
        XCTAssertTrue(AgentStream.isAccountProblem("Failed to authenticate: OAuth session expired"))
        XCTAssertFalse(AgentStream.isAccountProblem("npm test failed"))
    }

    func testCodexUsage() throws {
        let out = """
        {"id":1,"result":{"userAgent":"x"}}
        {"id":2,"result":{"rateLimits":{"primary":{"usedPercent":7,"windowDurationMins":300,"resetsAt":1798668796},"secondary":{"usedPercent":3,"windowDurationMins":10080,"resetsAt":1799230874},"planType":"plus"}}}
        """
        let reading = try XCTUnwrap(UsageParser.codex(out))
        XCTAssertEqual(reading.windows.map(\.label), ["5h", "Week"])
        XCTAssertEqual(reading.plan, "Plus")
    }

    func testAntigravityUsageSkipsWarnings() {
        let out = #"""
        warning: something {odd}
        {"status":"SUCCESS","command":{"name":"usage","data":{"groups":[{"name":"Gemini Models","buckets":[{"window":"weekly","remaining_fraction":0.25,"reset_time":"2027-01-06T17:51:45Z"},{"window":"5h","remaining_fraction":1}]}]}}}
        """#
        let groups = UsageParser.antigravity(out)
        XCTAssertEqual(groups.first?.windows.map(\.used), [0.75, 0])
    }

    func testAgentStreams() {
        XCTAssertEqual(AgentStream.parse(#"{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Edit","input":{"file_path":"/a/b.swift"}}]}}"#, provider: .claude), [.status("Editing b.swift")])
        XCTAssertEqual(AgentStream.parse(#"{"type":"assistant","parent_tool_use_id":"x","message":{"content":[{"type":"text"}]}}"#, provider: .claude), [])
        XCTAssertEqual(AgentStream.parse(#"{"type":"result","is_error":false,"result":"ok"}"#, provider: .claude), [.finished(text: "ok", ok: true)])
        XCTAssertEqual(AgentStream.parse(#"{"type":"item.started","item":{"type":"command_execution","command":"/bin/zsh -lc 'npm test'"}}"#, provider: .codex), [.status("Running npm test")])
        XCTAssertEqual(AgentStream.codexMessage(#"{"type":"item.completed","item":{"type":"agent_message","text":"ok"}}"#), "ok")
        XCTAssertEqual(AgentStream.parse("not json", provider: .claude), [])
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

    func testMeetingLinkAndFormat() {
        XCTAssertEqual(MeetingLink.find(in: [nil, "Join: https://us02web.zoom.us/j/123?pwd=x now"])?.absoluteString, "https://us02web.zoom.us/j/123?pwd=x")
        XCTAssertNil(MeetingLink.find(in: ["https://example.com"]))
        XCTAssertEqual(Format.duration(3_720), "1h 2m")
        XCTAssertEqual(Format.duration(90_000), "1d 1h")
        XCTAssertEqual(Format.due(day(-2), now: now, calendar: calendar), "2d late")
    }
}
