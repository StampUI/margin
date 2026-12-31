import XCTest
@testable import MarginCore

final class UsageTests: MarginTestCase {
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

    func testResetDatesAcceptFractionsAndOffsets() throws {
        func same(_ a: Date?, _ b: Date, _ m: String = "", line: UInt = #line) {
            XCTAssertEqual(a?.timeIntervalSince1970 ?? 0, b.timeIntervalSince1970, accuracy: 0.0001, m, line: line)
        }
        let base = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-31T11:30:00Z"))
        same(UsageParser.date("2026-12-31T11:30:00Z"), base)
        same(UsageParser.date("2026-12-31T11:30:00.123456789Z"), base.addingTimeInterval(0.123456789))
        same(UsageParser.date("2026-12-31T11:30:00.5+00:00"), base.addingTimeInterval(0.5))
        same(UsageParser.date("2026-12-31T13:30:00+02:00"), base)
        same(UsageParser.date("2026-12-31T13:30:00.25+0200"), base.addingTimeInterval(0.25))
        same(UsageParser.date("2026-12-31T17:00:00+0530"), base)
        same(UsageParser.date("2026-12-31T06:30:00-05"), base)
        same(UsageParser.date("2026-12-31T11:30:00.250"), base.addingTimeInterval(0.25), "no zone means UTC")
        same(UsageParser.date(1798716600.0), base)
        same(UsageParser.date(1798716600000.0), base)
        XCTAssertNil(UsageParser.date("soon"))
        XCTAssertNil(UsageParser.date(nil))
    }
}
