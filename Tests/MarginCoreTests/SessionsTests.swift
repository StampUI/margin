import XCTest
@testable import MarginCore

final class SessionsTests: MarginTestCase {
    func testWaitingSessions() {
        let out = #"""
        [{"pid":1,"cwd":"/a/northwind","status":"waiting","waitingFor":"permission prompt"},{"pid":2,"cwd":"/a/halo","status":"busy"},{"pid":3,"cwd":"/a/site","status":"waiting","waitingFor":"input needed"}]
        """#
        let found = AgentSession.waiting(in: out)
        XCTAssertEqual(found.map(\.name), ["northwind", "site"])
        XCTAssertEqual(found.map(\.reason), ["needs permission", "needs your answer"])
        XCTAssertEqual(AgentSession.waiting(in: "unknown command"), [])
    }
}
