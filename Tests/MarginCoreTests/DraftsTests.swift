import XCTest
@testable import MarginCore

final class DraftsTests: MarginTestCase {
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
    }

    func testAtMostTwentyWaitAndOldPayloadsGo() {
        let capped = Drafts.tidy((0..<40).map { Draft(text: "\($0)", flavours: [], app: "a", at: now.addingTimeInterval(-Double($0) * 60)) }, now: now)
        XCTAssertEqual(capped.count, Drafts.limit)
        XCTAssertEqual(capped.first?.text, "0")
        XCTAssertEqual(capped.last?.text, "19")

        let rich: [[String: Data]] = [["public.utf8-plain-text": Data("hi".utf8), "public.rtf": Data(count: 64)]]
        let picture: [[String: Data]] = [["public.png": Data(count: 64)]]
        let week = Drafts.payloadAge
        let tidied = Drafts.tidy([
            Draft(text: "fresh", flavours: rich, app: nil, at: now.addingTimeInterval(-week + 60)),
            Draft(text: "old", flavours: rich, app: nil, at: now.addingTimeInterval(-week - 60)),
            Draft(text: "Picture", flavours: picture, app: nil, at: now.addingTimeInterval(-week - 120)),
        ], now: now)
        XCTAssertEqual(tidied.map(\.text), ["fresh", "old"])
        XCTAssertEqual(tidied[0].flavours, rich)
        XCTAssertEqual(tidied[1].flavours, [])
        XCTAssertEqual(tidied[1].payload, [["public.utf8-plain-text": Data("old".utf8)]])
    }

    func testBlankCutGoesBack() {
        let text: [[String: Data]] = [["public.utf8-plain-text": Data(" \n\t ".utf8)]]
        XCTAssertEqual(Drafts.judge(text: " \n\t ", flavours: text), .putBack)
        XCTAssertEqual(Drafts.judge(text: "", flavours: text), .putBack)
        XCTAssertEqual(Drafts.judge(text: "fix the cart", flavours: text), .park)
        XCTAssertEqual(Drafts.judge(text: nil, flavours: [["public.png": Data(count: 4)]]), .park)
        XCTAssertEqual(Drafts.judge(text: nil, flavours: []), .nothing)
    }
}
