import XCTest
@testable import MarginCore

final class ForecastTests: MarginTestCase {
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

    func testWindowLength() {
        XCTAssertEqual(Forecast.length("5h"), 5 * 3_600)
        XCTAssertEqual(Forecast.length("Week"), 7 * 86_400)
        XCTAssertEqual(Forecast.length("7d"), 7 * 86_400)
        XCTAssertEqual(Forecast.length("Day"), 86_400)
        XCTAssertEqual(Forecast.length("24h"), 86_400)
        XCTAssertNil(Forecast.length("Limit"))
        XCTAssertNil(Forecast.length("Gemini Pro"))
        XCTAssertNil(Forecast.length(""))
        XCTAssertNil(Forecast.length("h"))
    }

    func testPace() {
        let five = { (reset: TimeInterval) in UsageWindow(label: "5h", used: 0.2, resetsAt: self.now.addingTimeInterval(reset)) }
        XCTAssertEqual(Forecast.pace(five(5 * 3_600), now: now)!, 0, accuracy: 0.0001, "start")
        XCTAssertEqual(Forecast.pace(five(2.5 * 3_600), now: now)!, 0.5, accuracy: 0.0001, "middle")
        XCTAssertEqual(Forecast.pace(five(0), now: now)!, 1, accuracy: 0.0001, "end")
        XCTAssertEqual(Forecast.pace(UsageWindow(label: "Week", used: 0, resetsAt: now.addingTimeInterval(1.75 * 86_400)), now: now)!, 0.75, accuracy: 0.0001)
        XCTAssertNil(Forecast.pace(UsageWindow(label: "Limit", used: 0.2, resetsAt: now.addingTimeInterval(3_600)), now: now), "unknown label")
        XCTAssertNil(Forecast.pace(UsageWindow(label: "5h", used: 0.2, resetsAt: nil), now: now), "no reset time")
        XCTAssertNil(Forecast.pace(five(-60), now: now), "already reset")
        XCTAssertEqual(Forecast.pace(five(9 * 3_600), now: now)!, 0, accuracy: 0.0001, "reset further than the window: clamped")
    }

    func testWeeklyRunsOut() {
        // Half the week gone, 80% used: the rest lasts 0.2 / (0.8 / 3.5 days) = 0.875 days, well before the reset in 3.5 days.
        let hot = UsageWindow(label: "Week", used: 0.8, resetsAt: now.addingTimeInterval(3.5 * 86_400))
        XCTAssertEqual(Forecast.runsOut(hot, now: now)!.timeIntervalSince(now), 0.875 * 86_400, accuracy: 1)
        XCTAssertNil(Forecast.runsOut(UsageWindow(label: "Week", used: 0.4, resetsAt: now.addingTimeInterval(3.5 * 86_400)), now: now), "behind pace")
        XCTAssertNil(Forecast.runsOut(UsageWindow(label: "Week", used: 0.3, resetsAt: now.addingTimeInterval(6.9 * 86_400)), now: now), "too early to tell")
        XCTAssertNil(Forecast.runsOut(UsageWindow(label: "Week", used: 0.24, resetsAt: now.addingTimeInterval(6.25 * 86_400)), now: now), "a day and a half in is still too early")
        XCTAssertNil(Forecast.runsOut(UsageWindow(label: "Week", used: 1, resetsAt: now.addingTimeInterval(3 * 86_400)), now: now), "already spent")
        XCTAssertNil(Forecast.runsOut(UsageWindow(label: "5h", used: 0.9, resetsAt: now.addingTimeInterval(3_600)), now: now), "short windows use readings")
        XCTAssertNil(Forecast.runsOut(UsageWindow(label: "Limit", used: 0.9, resetsAt: now.addingTimeInterval(86_400)), now: now), "unknown length")
        // Just ahead of pace runs out within the last hour before reset: too close to call.
        XCTAssertNil(Forecast.runsOut(UsageWindow(label: "Week", used: 0.501, resetsAt: now.addingTimeInterval(3.5 * 86_400)), now: now))
    }
}
