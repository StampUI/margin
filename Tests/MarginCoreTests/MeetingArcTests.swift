import XCTest
@testable import MarginCore

final class MeetingArcTests: MarginTestCase {
    private func at(_ minutes: Double) -> Date { now.addingTimeInterval(minutes * 60) }

    func testNoMeeting() {
        XCTAssertEqual(MeetingArc.phase([], now: now, calendar: calendar), .none)
        XCTAssertNil(MeetingArc.nextFire([], now: now, calendar: calendar))
        XCTAssertNil(MeetingArc.Phase.none.progress)
    }

    func testAllDayIgnored() {
        let slots = [MeetingArc.Slot(start: calendar.startOfDay(for: now), allDay: true), MeetingArc.Slot(start: at(5), allDay: true)]
        XCTAssertNil(MeetingArc.pick(slots, now: now, calendar: calendar))
        XCTAssertEqual(MeetingArc.phase(slots, now: now, calendar: calendar), .none)
    }

    func testGrowsThenCloses() {
        let slots = [MeetingArc.Slot(start: at(60))]
        XCTAssertEqual(MeetingArc.phase(slots, now: now, calendar: calendar), .none)
        XCTAssertEqual(MeetingArc.nextFire(slots, now: now, calendar: calendar), at(45), "one timer to fifteen minutes before")
        XCTAssertEqual(MeetingArc.phase(slots, now: at(45), calendar: calendar), .growing(0))
        XCTAssertEqual(MeetingArc.phase(slots, now: at(52.5), calendar: calendar).progress!, 0.5, accuracy: 0.0001)
        XCTAssertEqual(MeetingArc.nextFire(slots, now: at(52.5), calendar: calendar), at(53))
        XCTAssertEqual(MeetingArc.nextFire(slots, now: at(59.8), calendar: calendar), at(60), "lands on the start")
        XCTAssertEqual(MeetingArc.phase(slots, now: at(60), calendar: calendar), .closed)
        XCTAssertEqual(MeetingArc.Phase.closed.progress, 1)
        XCTAssertEqual(MeetingArc.nextFire(slots, now: at(60), calendar: calendar), at(62))
        XCTAssertEqual(MeetingArc.phase(slots, now: at(62), calendar: calendar), .none)
        XCTAssertNil(MeetingArc.nextFire(slots, now: at(62), calendar: calendar))
    }

    func testAlreadyStarted() {
        let slots = [MeetingArc.Slot(start: at(-1)), MeetingArc.Slot(start: at(-30))]
        XCTAssertEqual(MeetingArc.phase(slots, now: now, calendar: calendar), .closed, "a minute in: still closed")
        XCTAssertEqual(MeetingArc.phase(slots, now: at(1.5), calendar: calendar), .none)
        XCTAssertEqual(MeetingArc.pick(slots, now: now, calendar: calendar), 0)
    }

    func testBackToBack() {
        let slots = [MeetingArc.Slot(start: at(30)), MeetingArc.Slot(start: at(0)), MeetingArc.Slot(start: at(5))]
        // The first one holds its closed ring, then the next one takes over part grown.
        XCTAssertEqual(MeetingArc.phase(slots, now: at(1), calendar: calendar), .closed)
        XCTAssertEqual(MeetingArc.nextFire(slots, now: at(1), calendar: calendar), at(2))
        XCTAssertEqual(MeetingArc.phase(slots, now: at(2), calendar: calendar).progress!, 12.0 / 15, accuracy: 0.0001)
        XCTAssertEqual(MeetingArc.pick(slots, now: at(8), calendar: calendar), 0)
        XCTAssertEqual(MeetingArc.phase(slots, now: at(16), calendar: calendar).progress!, 1.0 / 15, accuracy: 0.0001)
    }

    func testOnlyToday() {
        // 10:00 UTC; a meeting just after midnight tomorrow is not today's.
        let slots = [MeetingArc.Slot(start: day(1).addingTimeInterval(5 * 60))]
        XCTAssertNil(MeetingArc.pick(slots, now: day(1).addingTimeInterval(-6 * 60), calendar: calendar))
        XCTAssertEqual(MeetingArc.phase(slots, now: day(1).addingTimeInterval(-6 * 60), calendar: calendar), .none)
    }

    func testDaylightSaving() {
        // New York springs forward at 02:00 on 8 March 2026: 01:55 to 03:05 is ten real minutes.
        var york = Calendar(identifier: .gregorian)
        york.timeZone = TimeZone(identifier: "America/New_York")!
        let before = york.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 1, minute: 55))!
        let start = york.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 3, minute: 5))!
        XCTAssertEqual(start.timeIntervalSince(before), 600)
        let slots = [MeetingArc.Slot(start: start)]
        XCTAssertEqual(MeetingArc.phase(slots, now: before, calendar: york).progress!, 5.0 / 15, accuracy: 0.0001)
        XCTAssertEqual(MeetingArc.nextFire(slots, now: before.addingTimeInterval(-600), calendar: york), start.addingTimeInterval(-900))
    }
}
