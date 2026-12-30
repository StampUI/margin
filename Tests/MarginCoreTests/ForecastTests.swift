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
}
