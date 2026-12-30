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

    func testBigTaskRisesBeforeItsDueDate() {
        // Thursday. Due next Wednesday leaves Thu, Fri, Mon, Tue, Wed: five working days.
        XCTAssertEqual(TaskOrder.workingDays(from: now, to: day(6), calendar: calendar), 5)
        func site(_ steps: Int) -> TaskItem { TaskItem(title: "site", steps: (0..<steps).map { Step(title: "\($0)") }, due: day(6), createdAt: day(-1)) }
        XCTAssertFalse(site(4).isPressing(now: now, calendar: calendar))
        XCTAssertTrue(site(5).isPressing(now: now, calendar: calendar))
        XCTAssertFalse(TaskItem(title: "no steps", due: day(1), createdAt: day(-1)).isPressing(now: now, calendar: calendar))
        let other = TaskItem(title: "other", createdAt: day(-1))
        XCTAssertEqual(TaskOrder.arrange([other, site(5)], now: now, calendar: calendar).map(\.title), ["site", "other"])
        XCTAssertEqual(TaskOrder.arrange([other, site(4)], now: now, calendar: calendar).map(\.title), ["other", "site"])
    }

    func testForgottenTasksTakeTurns() {
        var tasks = [TaskItem(title: "a", createdAt: day(-30)), TaskItem(title: "b", createdAt: day(-20)), TaskItem(title: "c", createdAt: day(-10))]
        var seen: [String] = []
        for offset in 0..<12 {
            let today = day(offset)
            guard let turn = TaskOrder.forgotten(tasks, now: today, calendar: calendar) else { return XCTFail() }
            if !turn.hasTurn(now: today) { tasks[tasks.firstIndex { $0.id == turn.id }!].turnAt = today }
            seen.append(turn.title)
        }
        XCTAssertEqual(seen.joined(), "aaabbbcccaaa")
    }

    func testWaiting() {
        let parsed = add("waiting Ada: logo feedback friday")
        XCTAssertEqual(parsed, QuickAdd(title: "logo feedback", steps: [], due: nil, waitingOn: "Ada", waitUntil: day(1)))
        XCTAssertEqual(add("Waiting for Ada Lovelace: logo")?.waitingOn, "Ada Lovelace")
        XCTAssertEqual(add("Waiting for Ada: logo")?.waitUntil, day(5), "three working days after a Thursday is Tuesday")
        XCTAssertEqual(add("bekliyorum Ada: logo yarın")?.waitUntil, day(1))
        XCTAssertNil(add("Waiting room sofa")?.waitingOn)
        let task = TaskItem(parsed!, now: now), other = TaskItem(title: "other", createdAt: now)
        XCTAssertEqual(TaskOrder.arrange([other, task], now: now, calendar: calendar).map(\.title), ["other"])
        XCTAssertEqual(TaskOrder.waiting([other, task], now: now).map(\.title), ["logo feedback"])
        XCTAssertEqual(TaskOrder.arrange([other, task], now: day(1), calendar: calendar).map(\.title), ["logo feedback", "other"])
    }

    func testOldTaskFilesStillLoad() throws {
        let old = #"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"x","steps":[],"createdAt":1,"touchedAt":1,"focusSeconds":0}]"#
        XCTAssertEqual(try JSONDecoder().decode([TaskItem].self, from: Data(old.utf8)).first?.title, "x")
    }

    func testWaitingSessions() {
        let out = #"""
        [{"pid":1,"cwd":"/a/northwind","status":"waiting","waitingFor":"permission prompt"},{"pid":2,"cwd":"/a/halo","status":"busy"},{"pid":3,"cwd":"/a/site","status":"waiting","waitingFor":"input needed"}]
        """#
        let found = AgentSession.waiting(in: out)
        XCTAssertEqual(found.map(\.name), ["northwind", "site"])
        XCTAssertEqual(found.map(\.reason), ["needs permission", "needs your answer"])
        XCTAssertEqual(AgentSession.waiting(in: "unknown command"), [])
    }

    func testForecast() {
        let reset = now.addingTimeInterval(4 * 3_600)
        func samples(_ used: [Double], reset: Date) -> [Forecast.Sample] {
            used.enumerated().map { .init(at: now.addingTimeInterval(Double($0.offset - used.count + 1) * 900), used: $0.element, resetsAt: reset) }
        }
        // 30 points in 45 minutes, 40 left: one hour to go.
        XCTAssertEqual(Forecast.runsOut(samples([0.3, 0.4, 0.5, 0.6], reset: reset), now: now)!.timeIntervalSince(now), 3_600, accuracy: 1)
        XCTAssertNil(Forecast.runsOut(samples([0.3, 0.6], reset: reset), now: now), "two readings are a guess")
        XCTAssertNil(Forecast.runsOut(samples([0.6, 0.61, 0.62, 0.62], reset: reset), now: now), "barely used")
        XCTAssertNil(Forecast.runsOut(samples([0.3, 0.4, 0.5, 0.6], reset: now.addingTimeInterval(1_800)), now: now), "resets first")
    }

    func testDraftsAreNeverLostUnused() {
        func draft(_ text: String, _ app: String, _ minutes: Double, used: Double? = nil) -> Draft {
            var draft = Draft(text: text, flavours: [], app: app, at: now.addingTimeInterval(-minutes * 60))
            draft.usedAt = used.map { now.addingTimeInterval(-$0 * 60) }
            return draft
        }
        XCTAssertEqual(draft("\n  \n  fix the cart\nand more", "a", 0).title, "fix the cart")
        let drafts = [draft("old", "chat", 50_000), draft("mail", "mail", 5), draft("just used", "chat", 9, used: 10), draft("used long ago", "chat", 200, used: 100)]
        XCTAssertEqual(Drafts.tidy(drafts, now: now).map(\.text), ["mail", "old", "just used"])
        XCTAssertEqual(Drafts.next(drafts, app: "chat")?.text, "old")
        XCTAssertEqual(Drafts.next(drafts, app: "notes")?.text, "mail")
        XCTAssertEqual(Drafts.tidy((0..<40).map { draft("\($0)", "a", Double($0)) }, now: now).count, 40)
    }

    func testOnlyCallAppsCountAsACall() {
        XCTAssertTrue(CallApps.inCall(microphone: ["com.google.Chrome.helper"]))
        XCTAssertTrue(CallApps.inCall(microphone: ["com.apple.CoreSpeech", "us.zoom.xos"]))
        XCTAssertFalse(CallApps.inCall(microphone: ["com.apple.VoiceMemos", "com.apple.CoreSpeech"]))
        XCTAssertFalse(CallApps.inCall(microphone: []))
    }

    // MARK: Reminders

    /// Runs one round of sync against a pretend Reminders list.
    private func sync(_ tasks: inout [TaskItem], _ list: inout [ReminderSync.Remote], _ state: inout ReminderSync.State) {
        let plan = ReminderSync.plan(tasks: tasks, remote: list, state: state, now: now, calendar: calendar)
        tasks = plan.tasks; state = plan.state
        list.removeAll { plan.remove.contains($0.id) }
        for item in plan.update { list[list.firstIndex { $0.id == item.id }!] = item }
        for task in plan.create {
            let id = "r\(UUID())"
            list.append(.init(id: id, title: task.title, due: task.due, done: false)); state.link(id, to: task)
        }
        // A second round right after must find nothing to do.
        let again = ReminderSync.plan(tasks: tasks, remote: list, state: state, now: now, calendar: calendar)
        XCTAssertEqual(again, .init(tasks: tasks, state: state))
    }

    func testRemindersBothWays() {
        var tasks = [TaskItem(title: "Mac task", createdAt: day(-1))], list: [ReminderSync.Remote] = [], state = ReminderSync.State()
        sync(&tasks, &list, &state)
        XCTAssertEqual(list.map(\.title), ["Mac task"])

        list.append(.init(id: "phone", title: "Northwind: logo, landing friday", due: nil, done: false))
        sync(&tasks, &list, &state)
        XCTAssertEqual(tasks.first?.title, "Northwind"); XCTAssertEqual(tasks.first?.steps.map(\.title), ["logo", "landing"])
        XCTAssertEqual(list.last, .init(id: "phone", title: "Northwind", due: day(1), done: false))

        list[0].done = true; tasks[0].title = "Northwind site"
        sync(&tasks, &list, &state)
        XCTAssertNotNil(tasks[1].doneAt); XCTAssertEqual(list[1].title, "Northwind site")

        tasks.removeAll { $0.title == "Northwind site" }
        sync(&tasks, &list, &state)
        XCTAssertEqual(list.map(\.title), ["Mac task"])
    }

    func testRemindersNeverLoseATask() {
        var tasks = [TaskItem(title: "a", createdAt: now), TaskItem(title: "b", createdAt: now)], list: [ReminderSync.Remote] = [], state = ReminderSync.State()
        sync(&tasks, &list, &state)
        // iCloud has not loaded yet: nothing is dropped or sent twice.
        let empty = ReminderSync.plan(tasks: tasks, remote: [], state: state, now: now, calendar: calendar)
        XCTAssertEqual(empty, .init(tasks: tasks, state: state))
        // New identifiers after a full sync.
        list = list.map { .init(id: "new" + $0.id, title: $0.title, due: $0.due, done: $0.done) }
        sync(&tasks, &list, &state)
        XCTAssertEqual(tasks.count, 2); XCTAssertEqual(list.count, 2)
        // Deleted on the phone: stays on the Mac, is not sent back.
        list.removeAll { $0.title == "a" }
        sync(&tasks, &list, &state)
        XCTAssertEqual(tasks.map(\.title), ["a", "b"]); XCTAssertEqual(list.map(\.title), ["b"])
        // A lost task file must not wipe the phone.
        list.append(.init(id: "c", title: "c", due: nil, done: false)); sync(&tasks, &list, &state)
        XCTAssertEqual(ReminderSync.plan(tasks: [], remote: list, state: state, now: now, calendar: calendar).remove, [])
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
