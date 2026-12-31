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

    func testMailPrefixAndClockTimesAreNotSteps() {
        XCTAssertEqual(add("Re: invoice"), QuickAdd(title: "Re: invoice", steps: [], due: nil))
        XCTAssertEqual(add("FWD: contract, sign friday")?.steps, [])
        XCTAssertEqual(add("10:30 call"), QuickAdd(title: "10:30 call", steps: [], due: nil))
        XCTAssertEqual(add("Call at 10: 30"), QuickAdd(title: "Call at 10: 30", steps: [], due: nil))
        XCTAssertEqual(add("Re: Studio: logo, web")?.steps, [], "a mail prefix wins, nothing is split")
    }

    func testShortWeekdaysNeedOnOrBy() {
        XCTAssertNil(add("Call mom sat")?.due)
        XCTAssertNil(add("Lunch in the sun")?.due)
        XCTAssertNil(add("Review mon")?.due)
        XCTAssertNil(add("Pick up wed")?.due)
        XCTAssertEqual(add("Call mom on sat"), QuickAdd(title: "Call mom", steps: [], due: day(2)))
        XCTAssertEqual(add("Pick up by wed"), QuickAdd(title: "Pick up", steps: [], due: day(6)))
        XCTAssertEqual(add("Call mom saturday"), QuickAdd(title: "Call mom", steps: [], due: day(2)))
        XCTAssertEqual(add("Meeting on friday"), QuickAdd(title: "Meeting", steps: [], due: day(1)))
        // These short forms stay as the README says.
        XCTAssertEqual(add("Dinner fri")?.due, day(1))
    }

    func testWeekdayNeedsAnotherWordAndAWholeWord() {
        XCTAssertEqual(add("Friday"), QuickAdd(title: "Friday", steps: [], due: nil))
        XCTAssertEqual(add("by friday"), QuickAdd(title: "by friday", steps: [], due: nil))
        XCTAssertEqual(add("on sat"), QuickAdd(title: "on sat", steps: [], due: nil))
        XCTAssertNil(add("Plan the notfriday")?.due)
        XCTAssertNil(add("Plan Re:friday")?.due)
        XCTAssertEqual(add("cuma")?.due, nil)
        XCTAssertEqual(add("Rapor cuma")?.due, day(1))
        XCTAssertEqual(add("Rapor cumartesi")?.due, day(2))
    }
}
