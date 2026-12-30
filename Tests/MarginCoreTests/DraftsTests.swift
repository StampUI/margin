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
        XCTAssertEqual(Drafts.tidy((0..<40).map { draft("\($0)", "a", Double($0)) }, now: now).count, 40)
    }
}
