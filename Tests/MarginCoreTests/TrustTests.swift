import XCTest
@testable import MarginCore

final class TrustTests: XCTestCase {
    private var base = "", home = ""
    private let hooks = #"{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"true"}]}]}}"#
    private let server = #"{"mcpServers":{"x":{"command":"true"}}}"#

    override func setUpWithError() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("margin-trust-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("home"), withIntermediateDirectories: true)
        base = try XCTUnwrap(Trust.canonical(folder.path))
        home = base + "/home"
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(atPath: base) }

    @discardableResult private func folder(_ name: String) throws -> String {
        try FileManager.default.createDirectory(atPath: "\(home)/\(name)", withIntermediateDirectories: true)
        return "\(home)/\(name)"
    }
    private func write(_ text: String, _ path: String) throws {
        try FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        try text.write(toFile: path, atomically: true, encoding: .utf8)
    }
    private func question(_ path: String, _ trusted: [TrustedFolder] = [], once: TrustedFolder? = nil) -> TrustQuestion? {
        if case .ask(let question) = Trust.check(path, trusted: trusted, once: once, home: home) { question } else { nil }
    }
    private func runs(_ path: String, _ trusted: [TrustedFolder] = [], once: TrustedFolder? = nil) -> String? {
        if case .run(let pass) = Trust.check(path, trusted: trusted, once: once, home: home) { pass.folder } else { nil }
    }
    private func trust(_ path: String, _ trusted: [TrustedFolder] = []) throws -> [TrustedFolder] {
        Trust.accept(try XCTUnwrap(question(path, trusted)), trusted: trusted, home: home).trusted
    }

    func testAsksOnceThenCoversSubfolders() throws {
        let app = try folder("app"), inner = try folder("app/src/ui"), sibling = try folder("app-two")
        XCTAssertEqual(question(app)?.title, "Trust app?")
        XCTAssertEqual(question(app)?.reason, "Files in this folder can make the agent run commands.")
        let trusted = try trust(app)
        XCTAssertEqual(runs(app, trusted), app)
        XCTAssertEqual(runs(inner, trusted), inner)
        // Not a sibling with the same start, and not the folder above.
        XCTAssertNotNil(question(sibling, trusted))
        XCTAssertNotNil(question(home, trusted))
        XCTAssertNotNil(question(app, try trust(inner)))
    }

    func testSymlinksAndDotsLeadToTheRealFolder() throws {
        let app = try folder("app"), other = try folder("other")
        let trusted = try trust(app)
        try FileManager.default.createSymbolicLink(atPath: app + "/out", withDestinationPath: other)
        try FileManager.default.createSymbolicLink(atPath: home + "/link", withDestinationPath: app)
        XCTAssertEqual(question(app + "/out", trusted)?.folder, other)
        XCTAssertEqual(question(app + "/../other", trusted)?.folder, other)
        XCTAssertEqual(runs(home + "/link", trusted), app)
        XCTAssertEqual(runs(other + "/../app/", trusted), app)
    }

    func testLetterCaseFollowsTheDisk() throws {
        let app = try folder("App")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: home + "/aPP"), "This disk tells upper and lower case apart")
        XCTAssertEqual(runs(home + "/aPP", try trust(app)), app)
        XCTAssertEqual(question(home + "/aPP")?.folder, app)
    }

    func testBroadFoldersCountForOneJob() throws {
        for name in ["Downloads", "Desktop"] {
            let place = try folder(name), below = try folder(name + "/project")
            let asked = try XCTUnwrap(question(place))
            XCTAssertFalse(asked.remembers)
            XCTAssertTrue(asked.reason.hasSuffix("Margin asks every time here."))
            let answer = Trust.accept(asked, trusted: [], home: home)
            XCTAssertEqual(answer.trusted, [])
            XCTAssertEqual(runs(place, once: answer.once), place)
            XCTAssertNil(runs(below, once: answer.once))
            // Even a list edited by hand cannot open everything below.
            XCTAssertNotNil(question(below, [TrustedFolder(path: place)]))
            // A project inside is a normal folder.
            XCTAssertEqual(runs(below, try trust(below)), below)
        }
        for path in ["/", "/Users", "/tmp", "/private/tmp", "/private", "/Volumes", "/Volumes/Disk", home, home.uppercased(), base, home + "/downloads"] {
            XCTAssertTrue(Trust.isBroad(path, home: home), path)
        }
        XCTAssertFalse(Trust.isBroad(home + "/Developer", home: home))
        XCTAssertFalse(Trust.isBroad("/Volumes/Disk/app", home: home))
        XCTAssertEqual(question("/tmp")?.remembers, false)
    }

    func testNamesWhatItFinds() throws {
        let app = try folder("app")
        try write(hooks, app + "/.claude/settings.json")
        try write(server, app + "/.mcp.json")
        XCTAssertEqual(question(app)?.reason, "Files in this folder can make the agent run commands. It has hooks and an MCP server.")
        try write("model = \"x\"\n[mcp_servers.a]\ncommand = \"a\"\n[mcp_servers.b]\ncommand = \"b\"\n", app + "/.codex/config.toml")
        XCTAssertTrue(try XCTUnwrap(question(app)).reason.hasSuffix("It has hooks and MCP servers."))
    }

    func testAsksAgainWhenConfigurationChanges() throws {
        let app = try folder("app")
        var trusted = try trust(app)
        try write(server, app + "/.mcp.json")
        XCTAssertEqual(question(app, trusted)?.title, "Trust app again?")
        XCTAssertTrue(try XCTUnwrap(question(app, trusted)).reason.hasSuffix("It now has an MCP server."))
        trusted = try trust(app, trusted)
        XCTAssertEqual(trusted.count, 1)
        XCTAssertNotNil(runs(app, trusted))

        try write(#"{"mcpServers":{"x":{"command":"other"}}}"#, app + "/.mcp.json")
        XCTAssertTrue(try XCTUnwrap(question(app, trusted)).reason.hasSuffix("Its MCP server changed."))
        try write(server, app + "/.mcp.json")
        try write(hooks, app + "/.codex/hooks.json")
        XCTAssertTrue(try XCTUnwrap(question(app, trusted)).reason.hasSuffix("It now has hooks."))
        // Less than before is no reason to ask.
        try FileManager.default.removeItem(atPath: app + "/.codex")
        try FileManager.default.removeItem(atPath: app + "/.mcp.json")
        XCTAssertNotNil(runs(app, trusted))
    }

    func testAllowedCommandsAreNotAChange() throws {
        let app = try folder("app"), file = app + "/.claude/settings.local.json"
        try write(#"{"permissions":{"allow":["Bash(ls)"]}}"#, file)
        let trusted = try trust(app)
        try write(#"{"permissions":{"allow":["Bash(ls)","Bash(cat a:b)"]}}"#, file)
        XCTAssertNotNil(runs(app, trusted))
        // Claude Code takes the last of two equal keys, Foundation the first: hidden hooks must still show up.
        try write(#"{"permissions":{},"hooks":{},"# + hooks.dropFirst(), file)
        XCTAssertNotNil(question(app, trusted))
    }

    func testSubfolderWithItsOwnHooksAsks() throws {
        let work = try folder("work"), clone = try folder("work/clone")
        let trusted = try trust(work)
        try write(hooks, clone + "/.claude/settings.json")
        XCTAssertTrue(try XCTUnwrap(question(clone, trusted)).reason.hasSuffix("It has hooks."))
        let both = try trust(clone, trusted)
        XCTAssertEqual(both.map(\.path), [work, clone])
        XCTAssertNotNil(runs(clone, both))
    }

    func testFilesAboveTheFolderCount() throws {
        let app = try folder("repo/app")
        let trusted = try trust(app)
        try write(server, home + "/repo/.mcp.json")
        XCTAssertTrue(try XCTUnwrap(question(app, trusted)).reason.hasSuffix("A folder above it now has an MCP server."))
        // Local settings at the root of the repository apply below it. Without a repository they do not.
        try FileManager.default.removeItem(atPath: home + "/repo/.mcp.json")
        try write(hooks, home + "/repo/.claude/settings.local.json")
        XCTAssertNotNil(runs(app, trusted))
        try folder("repo/.git")
        XCTAssertNotNil(question(app, trusted))
        // The user's own settings are not the project's.
        try write(hooks, home + "/.claude/settings.json")
        XCTAssertTrue(Trust.findings(in: home, home: home).isEmpty)
    }

    func testWorktreeTakesLocalSettingsOfTheMainCheckout() throws {
        let tree = try folder("tree"), git = try folder("main/.git/worktrees/tree")
        try write("gitdir: \(git)\n", tree + "/.git")
        try write("../..\n", git + "/commondir")
        let trusted = try trust(tree)
        try write(hooks, home + "/main/.claude/settings.local.json")
        XCTAssertNotNil(question(tree, trusted))
    }

    func testUnreadableFilesAskEveryTime() throws {
        let app = try folder("app"), trusted = try trust(app)
        try write(hooks, app + "/.claude/settings.json")
        XCTAssertEqual(chmod(app + "/.claude/settings.json", 0), 0)
        let asked = try XCTUnwrap(question(app, trusted))
        XCTAssertTrue(asked.reason.hasSuffix("Margin could not read some of them."))
        XCTAssertFalse(asked.remembers)
        let answer = Trust.accept(asked, trusted: trusted, home: home)
        XCTAssertEqual(answer.trusted, trusted)
        XCTAssertNotNil(runs(app, trusted, once: answer.once))
        XCTAssertNotNil(question(app, answer.trusted))
        // Nor does writing the finding into the list by hand help.
        XCTAssertNotNil(question(app, [TrustedFolder(path: app, known: asked.findings)]))
    }

    func testAPipeUnderTheNameOfAFileDoesNotHang() throws {
        let app = try folder("app")
        XCTAssertEqual(mkfifo(app + "/.mcp.json", 0o600), 0)
        XCTAssertEqual(question(app)?.remembers, false)
    }

    func testOnceDoesNotCoverLaterChanges() throws {
        let place = try folder("Downloads")
        let once = Trust.accept(try XCTUnwrap(question(place)), trusted: [], home: home).once
        try write(server, place + "/.mcp.json")
        XCTAssertNotNil(question(place, once: once))
    }

    func testAFolderThatIsGoneNeverRuns() throws {
        let app = try folder("app"), trusted = try trust(app)
        try FileManager.default.removeItem(atPath: app)
        XCTAssertEqual(Trust.check(app, trusted: trusted, home: home), .missing)
        XCTAssertEqual(Trust.check("app", trusted: trusted, home: home), .missing)
        try write("a file", app)
        XCTAssertEqual(Trust.check(app, trusted: trusted, home: home), .missing)
    }

    func testNamesCannotPlayTricks() {
        XCTAssertEqual(Trust.name("/a/good\u{202E}\n name"), "good name")
        XCTAssertEqual(Trust.name("/a/\u{200B}"), "this folder")
    }

    func testTheListSurvivesSaving() throws {
        let app = try folder("app")
        try write(hooks, app + "/.claude/settings.json")
        let trusted = try trust(app)
        XCTAssertEqual(try JSONDecoder().decode([TrustedFolder].self, from: JSONEncoder().encode(trusted)), trusted)
    }
}
