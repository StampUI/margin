# How it works

Margin is a SwiftPM package with two targets: `MarginCore` (logic, no UI) and `Margin` (the app). Swift 6 toolchain, macOS 14+.

## The clock

Source: [ClockTrigger.swift](../Sources/Margin/ClockTrigger.swift)

1. **Find the clock.** `CGWindowListCopyWindowInfo` lists on-screen windows. The clock is the rightmost menu bar window (layer 25, at the top of the display) owned by Control Center (`com.apple.controlcenter`).
2. **Take the click.** With Accessibility granted, a `CGEventTap` on the session watches left mouse down and up. It runs on its own thread, so a busy interface never slows the system's clicks. A mouse down inside the clock rectangle opens the panel and the event is swallowed, along with its matching mouse up. Notification Center never sees it.
3. **Modified clicks pass through.** If Shift, Option, Control or Command is held, the event is not touched. Shift-click opens Notification Center, and Option-click keeps its macOS meaning (Focus).
4. **Watchdog.** A timer checks every 2 seconds. If Accessibility was revoked, the tap is stopped so clicks are never stalled. If it was granted, the tap starts. If macOS disables the tap, it is re-enabled while trusted.
5. **Hover.** A global mouse-moved monitor needs no permission. Resting on the clock for 0.18 seconds opens the panel.

The shortcut uses a Carbon hotkey ([HotKey.swift](../Sources/Margin/HotKey.swift)), which needs no permission.

## Quota

Sources: [UsageStore.swift](../Sources/Margin/UsageStore.swift), [Usage.swift](../Sources/MarginCore/Usage.swift)

Margin asks each vendor's own CLI and parses the output. It never opens a token or credential.

- **Claude Code.** Every `~/.claude*` folder with a `.claude.json` is a candidate. For each, Margin runs `claude -p "/usage"` with `CLAUDE_CONFIG_DIR` set to that folder, then reads the profile (email, plan) and the quota windows the CLI wrote into `.claude.json`. The same login in several folders is shown once, with the newest reading.
- **Codex.** For each `~/.codex*` folder with an `auth.json` (the file is only checked for existence), Margin starts `codex app-server` with `CODEX_HOME` set and sends `account/read` and `account/rateLimits/read`.
- **Antigravity.** `agy -p "/usage"`.

Readings refresh every 15 minutes and after a job. If a read fails, the last good reading is kept. A window whose reset time has passed counts as full. Each account shows its tightest window as 28 ticks. "Auto" in the composer picks the account with the most quota left (Antigravity is not used for jobs).

## Resurfacing

Source: [Tasks.swift](../Sources/MarginCore/Tasks.swift)

Open tasks are ordered:

1. Overdue or due today, soonest first.
2. One forgotten task: among the rest, the one whose last touch is oldest, if that is 7 days or more ago. It shows an age label such as `12d`.
3. Everything else, in your own order.

Any action on a task counts as a touch.

Quick add parsing is in [QuickAdd.swift](../Sources/MarginCore/QuickAdd.swift).

## Agent runs

Source: [AgentRunner.swift](../Sources/Margin/AgentRunner.swift), [AgentEvents.swift](../Sources/MarginCore/AgentEvents.swift)

The composer runs one job at a time through your own `claude` or `codex`, in the folder you chose, with the account's own config folder. The prompt goes in on stdin. Margin reads the JSON event stream and turns it into short status lines, then shows the final answer. A follow-up resumes the same session while the folder and account stay the same.

| Access | Claude Code | Codex |
| --- | --- | --- |
| Read | `--permission-mode plan` | sandbox `read-only` |
| Edit | `--permission-mode acceptEdits` | sandbox `workspace-write` |
| Full | `--permission-mode bypassPermissions` | sandbox `danger-full-access` |

Codex runs with approval policy `never`. Full means the agent may run any command without asking. Folders offered in the picker come from the projects Claude Code already knows about.

## Activity

Source: [ActivityStore.swift](../Sources/Margin/ActivityStore.swift), [Activity.swift](../Sources/MarginCore/Activity.swift)

- **Apps.** Every 15 seconds, if you were active in the last 2 minutes and the screen is unlocked, the front app's bundle id is counted for the current hour. Turn it off in settings.
- **Agents.** Margin counts assistant and response entries in the session logs (`~/.claude*/projects`, `~/.codex*/sessions`) per hour for the last 7 days. A cache of read offsets avoids rescanning.

## Where data lives

Source: [Support.swift](../Sources/Margin/Support.swift)

JSON files in `~/Library/Application Support/Margin`: `tasks.json`, `activity.json`, `agent-scan.json`, `accounts.json`, `account-names.json`. A file Margin cannot read is moved aside (`.unreadable-<time>`) instead of overwritten. With `MARGIN_DEMO=1` nothing is read or written there.
