import XCTest
@testable import MarginCore

final class QuickAddTests: MarginTestCase {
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
}
