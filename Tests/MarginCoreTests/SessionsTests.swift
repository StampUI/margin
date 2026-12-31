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

    func testLogLinesBeforeTheList() {
        let out = """
        [info] checking sessions
        starting up...
        [{"pid":7,"cwd":"/a/halo","status":"waiting","waitingFor":"input needed"}]
        """
        XCTAssertEqual(AgentSession.waiting(in: out).map(\.name), ["halo"])
        let pretty = "warning: [odd] thing\n[\n  {\"pid\": 8, \"cwd\": \"/a/site\", \"status\": \"waiting\"}\n]\n"
        XCTAssertEqual(AgentSession.waiting(in: pretty).map(\.name), ["site"])
        XCTAssertEqual(AgentSession.waiting(in: "[info] nothing here\nno json"), [])
    }
}
