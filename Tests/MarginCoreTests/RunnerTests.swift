import XCTest
@testable import MarginCore

final class RunnerTests: XCTestCase {
    func testClaudePermissionModes() {
        XCTAssertEqual(Runner.arguments(for: .claude, access: .read, resume: nil),
                       ["-p", "--output-format", "stream-json", "--verbose", "--permission-mode", "plan"])
        XCTAssertEqual(Runner.arguments(for: .claude, access: .edit, resume: nil).suffix(2), ["--permission-mode", "acceptEdits"])
        XCTAssertEqual(Runner.arguments(for: .claude, access: .full, resume: "s1").suffix(4), ["--permission-mode", "bypassPermissions", "--resume", "s1"])
        // Only Full may skip permission prompts.
        for access in [AgentAccess.read, .edit] {
            XCTAssertFalse(Runner.arguments(for: .claude, access: access, resume: nil).contains("bypassPermissions"))
        }
    }

    func testCodexSandboxes() {
        XCTAssertEqual(Runner.arguments(for: .codex, access: .read, resume: nil),
                       ["exec", "--json", "--skip-git-repo-check", "-c", "sandbox_mode=\"read-only\"", "-c", "approval_policy=\"never\"", "-"])
        XCTAssertTrue(Runner.arguments(for: .codex, access: .edit, resume: nil).contains("sandbox_mode=\"workspace-write\""))
        XCTAssertEqual(Runner.arguments(for: .codex, access: .full, resume: "t1"),
                       ["exec", "resume", "--json", "--skip-git-repo-check", "-c", "sandbox_mode=\"danger-full-access\"", "-c", "approval_policy=\"never\"", "t1", "-"])
        for access in [AgentAccess.read, .edit] {
            XCTAssertFalse(Runner.arguments(for: .codex, access: access, resume: nil).joined().contains("danger-full-access"))
        }
    }

    func testSecretLookingKeysAreStripped() {
        let base = ["ANTHROPIC_API_KEY": "sk-ant", "ANTHROPIC_BASE_URL": "x", "CLAUDE_CODE_OAUTH_TOKEN": "t", "CLAUDE_CONFIG_DIR": "/other",
                    "OPENAI_API_KEY": "sk", "CODEX_HOME": "/other", "PATH": "/old", "HOME": "/Users/a", "LANG": "en_US.UTF-8"]
        let env = Runner.environment(from: base, path: "/new", provider: .claude, home: nil)
        XCTAssertEqual(env, ["PATH": "/new", "HOME": "/Users/a", "LANG": "en_US.UTF-8"])
        for key in base.keys where key != "PATH" && key != "HOME" && key != "LANG" { XCTAssertTrue(Runner.isStripped(key), key) }
        XCTAssertFalse(Runner.isStripped("HOME"))
    }

    func testLoginFolderAndHomeOverride() {
        let claude = Runner.environment(from: ["CLAUDE_CONFIG_DIR": "/mine"], path: "/p", provider: .claude, home: "/h/.claude-work")
        XCTAssertEqual(claude["CLAUDE_CONFIG_DIR"], "/h/.claude-work")
        let codex = Runner.environment(from: [:], path: "/p", provider: .codex, home: "/h/.codex-2", userHome: "/tmp/fake")
        XCTAssertEqual(codex["CODEX_HOME"], "/h/.codex-2")
        XCTAssertNil(codex["CLAUDE_CONFIG_DIR"])
        XCTAssertEqual(codex["HOME"], "/tmp/fake")
    }

    func testCaptureReadsOutput() async {
        let output = await Subprocess.capture("/bin/sh", ["-c", "echo hello; echo $MARGIN_T"], environment: ["MARGIN_T": "there"], timeout: 5)
        XCTAssertEqual(output, "hello\nthere\n")
    }

    func testCaptureStopsEarlyAndKillsTheGroup() async {
        let started = Date()
        let output = await Subprocess.capture("/bin/sh", ["-c", "echo ready; sleep 30 & sleep 30"], environment: [:], timeout: 10, until: { $0.contains("ready") })
        XCTAssertEqual(output, "ready\n")
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
    }

    func testTimeoutKillsTheProcessGroup() async throws {
        let started = Date()
        // The grandchild keeps the pipe open; only killing the whole group lets the capture end.
        let output = await Subprocess.capture("/bin/sh", ["-c", "echo $$; sleep 30 & sleep 30"], environment: [:], timeout: 1)
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
        let group = try XCTUnwrap(Int32(output.trimmingCharacters(in: .whitespacesAndNewlines)))
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertNotEqual(killpg(group, 0), 0, "Process group \(group) still has members")
    }

    func testExitCodeAndInput() async throws {
        let child = try Subprocess.spawn("/bin/sh", ["-c", "read line; echo got $line; exit 3"], environment: [:], directory: "/tmp", input: true)
        try child.input?.write(contentsOf: Data("x\n".utf8))
        let out = await Subprocess.readAll(child.output)
        let code = await child.exitCode()
        XCTAssertEqual(String(decoding: out, as: UTF8.self), "got x\n")
        XCTAssertEqual(code, 3)
    }

    func testMissingToolFailsToLaunch() {
        XCTAssertThrowsError(try Subprocess.spawn("/nonexistent/claude", [], environment: [:], directory: nil))
    }

    func testAnswerLinksOnlyOpenWebPages() {
        // A repository can steer what the agent writes; a click on its answer must not launch an app or open a file.
        let text = "[report](file:///tmp/repo/Report.app) [settings](x-apple.systempreferences:com.apple.preference.security) [shell](ssh://host) [docs](https://example.com/a) [plain](HTTP://example.com)"
        let rich = AgentStream.answer(text)
        let links = rich.runs.compactMap(\.link)
        XCTAssertEqual(links.map(\.absoluteString), ["https://example.com/a", "HTTP://example.com"])
        XCTAssertEqual(String(rich.characters), "report settings shell docs plain")
        XCTAssertEqual(String(AgentStream.answer("**bold** and `code`").characters), "bold and code")
    }
}
