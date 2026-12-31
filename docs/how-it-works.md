# How it works

Margin is a SwiftPM package with two targets: `MarginCore` (logic, no UI) and `Margin` (the app). Swift 6 toolchain, macOS 14+.

## The clock

Source: [ClockTrigger.swift](../Sources/Margin/ClockTrigger.swift)

1. **Find the clock.** `CGWindowListCopyWindowInfo` lists on-screen windows. The clock is the rightmost menu bar window (layer 25, at the top of the display) owned by Control Center (`com.apple.controlcenter`).
2. **Take the click.** With Accessibility granted, a `CGEventTap` on the session watches left mouse down and up. It runs on its own thread, so a busy interface never slows the system's clicks. A mouse down inside the clock rectangle opens the panel and the event is swallowed, along with its matching mouse up. Notification Center never sees it.
3. **Modified clicks pass through.** If Shift, Option, Control or Command is held, the event is not touched. Shift-click opens Notification Center, and Option-click keeps its macOS meaning (Focus).
4. **Watchdog.** macOS posts a notification when the Accessibility list changes, and Margin checks again right then, plus once a minute as a backstop. While the first window or Settings is open, or for 3 minutes after Margin asked, it checks every 2 seconds. If Accessibility was revoked, the tap is stopped so clicks are never stalled. If it was granted, the tap starts. If macOS disables the tap, it is re-enabled while trusted.
5. **Hover.** A global mouse-moved monitor needs no permission. Resting on the clock for 0.18 seconds opens the panel.

The shortcut uses a Carbon hotkey ([HotKey.swift](../Sources/Margin/HotKey.swift)), which needs no permission.

## Finding the tools

Source: [Support.swift](../Sources/Margin/Support.swift)

An app opened from the Finder gets a short `PATH`. So once per launch Margin starts your login shell (`$SHELL -lic`) and prints its `PATH`, then adds the usual folders (`~/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin` and a few more). `claude`, `codex` and `agy` are looked up there. Margin starts them with your environment, minus `CLAUDE*`, `ANTHROPIC_*`, `OPENAI_*` and `CODEX_*` variables, so a job never bills an API key by surprise.

## Quota

Sources: [UsageStore.swift](../Sources/Margin/UsageStore.swift), [Usage.swift](../Sources/MarginCore/Usage.swift)

Margin asks each vendor's own CLI and parses the output. It never opens a token or credential.

- **Claude Code.** Every `~/.claude*` folder with a `.claude.json` is a candidate. For each, Margin runs `claude -p "/usage"` with `CLAUDE_CONFIG_DIR` set to that folder, then reads the profile (email, plan) and the quota windows the CLI wrote into `.claude.json`. The same login in several folders is shown once, with the newest reading.
- **Codex.** For each `~/.codex*` folder with an `auth.json` (the file is only checked for existence), Margin starts `codex app-server` with `CODEX_HOME` set and sends `account/read` and `account/rateLimits/read`.
- **Antigravity.** `agy -p "/usage"`.

Readings refresh when you open the panel (if the last one is older than 5 minutes), every 15 minutes for the next 2 hours while you are at the Mac, and after a job. If a read fails, the last good reading is kept. A window whose reset time has passed counts as full. **Running out.** Margin keeps the 5-hour readings of the last hours in memory. With at least three of them, 25 minutes apart or more and a rise of 8 points, it projects when the quota ends. The time shows only if it is under 3 hours away and before the reset. For the other windows (daily, weekly), the reading itself is enough: once at least a fifth of the window has passed and you have used more than an even pace, Margin projects the end at the current rate. A brighter tick on the bar marks where an even pace would be now. Readings older than 30 minutes are dimmed.

Each account shows its tightest window as 28 ticks. "Auto" in the composer picks the account with the most quota left (Antigravity is not used for jobs).

## Resurfacing

Source: [Tasks.swift](../Sources/MarginCore/Tasks.swift)

Open tasks are ordered:

1. Overdue, due today, back from waiting, or pressing, soonest first. A task is pressing when its open steps are as many as the working days left, today and the due day included.
2. One forgotten task: not touched for 7 days or more. It shows an age label such as `12d`. Its turn starts when you open the panel and lasts 3 days, then the forgotten task shown longest ago follows.
3. Everything else, in your own order.

A task that waits for someone is left out until its day.

Any action on a task counts as a touch.

Quick add parsing is in [QuickAdd.swift](../Sources/MarginCore/QuickAdd.swift).

## Privacy mode

[Privacy.swift](../Sources/Margin/Privacy.swift). Anything can be marked: a section with the eye on its header, a row with a right-click, or everything with the eye at the top or Cmd+B. Marks are kept between launches. A click on a blurred row shows it until the panel closes.

Margin listens to Core Audio for the default microphone starting or stopping. Only then, and when the panel opens, it asks which apps are using the microphone. If one of them is a call app or a browser, everything is blurred until the call ends or you press the eye. Dictation tools and recorders do not count. This needs macOS 14.2 and no permission. A call without a microphone is not noticed.

Hidden text is not drawn at all: plain bars take its place, and those are blurred. The number of tasks and meetings stays visible.

## Parking text

[DraftStore.swift](../Sources/Margin/DraftStore.swift). One shortcut, Option+Shift+X by default.

1. Remember the clipboard, in every format it holds.
2. Send the app Cut. That parks a selection. If nothing was cut, send Select All and Cut, which parks the whole field. Text fields over 20,000 characters are left alone when the app reports their length.
3. Keep every format the app gave, so mentions and styling survive, and restore the clipboard.
4. If there was nothing to cut, the field is empty: put the newest parked text from this app back with Paste, or else the newest one, and restore the clipboard again.

Terminals have no Cut, so there text can only be put back. Parked text stays until you use or delete it. Once put back it stays in the panel for an hour, in case it landed in the wrong place. It is saved in `drafts.json` on your Mac. Content a password manager marked as secret is never written to disk.

Clipboard managers may record the text while it passes through.

## Agents waiting for you

Sources: [SessionStore.swift](../Sources/Margin/SessionStore.swift), [Sessions.swift](../Sources/MarginCore/Sessions.swift)

Every 30 seconds while you are at the Mac, every 5 minutes while you are away (no input for 2 minutes, screen locked or displays asleep), and when the panel opens, Margin runs `claude agents --json` for each signed-in Claude Code folder and keeps the sessions whose status is `waiting`. It works for sessions started in a terminal, an editor or another agent app. A click brings forward the app the session runs in, found by walking up its parent processes. Codex has no such listing, so its sessions are not shown. Turn it off in settings.

## Apple Reminders

Sources: [RemindersBridge.swift](../Sources/Margin/RemindersBridge.swift), [ReminderSync.swift](../Sources/MarginCore/ReminderSync.swift)

Off by default. When on, Margin keeps your tasks and one Reminders list named Margin the same. iCloud carries that list to your iPhone.

- Title, day and done travel both ways. If both sides changed the same field, the phone wins.
- Steps stay in Margin, because macOS gives apps no access to subtasks. The quick add line works on the phone too.
- A task deleted in Margin is deleted from the list. A reminder deleted on the phone stays in Margin.
- If none of the linked tasks is left in Margin, the task file was lost or replaced, so nothing is deleted from the list.

## Agent runs

Source: [AgentRunner.swift](../Sources/Margin/AgentRunner.swift), [AgentEvents.swift](../Sources/MarginCore/AgentEvents.swift)

The composer runs one job at a time through your own `claude` or `codex`, in the folder you chose, with the account's own config folder. The prompt goes in on stdin. Margin reads the JSON event stream and turns it into short status lines, then shows the final answer. A follow-up resumes the same session while the folder and account stay the same.

| Access | Claude Code | Codex |
| --- | --- | --- |
| Read | `--permission-mode plan` | sandbox `read-only` |
| Edit | `--permission-mode acceptEdits` | sandbox `workspace-write` |
| Full | `--permission-mode bypassPermissions` | sandbox `danger-full-access` |

Codex runs with approval policy `never`. Full means the agent may run any command without asking. Folders offered in the picker come from the projects Claude Code already knows about.

### Trusted folders

Source: [Trust.swift](../Sources/MarginCore/Trust.swift), [TrustStore.swift](../Sources/Margin/TrustStore.swift)

A folder from a stranger can hold files that run commands. Without a terminal, the tools do not ask about that:

- **Claude Code** (checked with 2.1.358). `claude -p` skips the trust question, as its `--help` says. It then runs the hooks in `.claude/settings.json` and starts the servers in `.mcp.json`, in Read access too. It also takes `.mcp.json` from every folder above, and `.claude/settings.local.json` from the root of the git repository or, in a worktree, from the main checkout.
- **Codex** (checked with 0.180). `codex exec` does not ask either, but leaves a project's `.codex` configuration off until you trust the project in Codex. Margin's question does not change that setting.

So Margin asks before the first job in a folder, and starts nothing until you answer. Every job passes the same check: a new one, a follow-up, and a retry on another account.

- Trust belongs to the real folder, with symlinks and `..` resolved, and covers its subfolders. A subfolder with hooks or servers of its own is asked about once.
- The home folder and everything above it, Desktop, Documents, Downloads, Library, the temporary folders, `/Users/Shared` and whole disks are never remembered. There a yes counts for one job.
- Margin keeps a SHA-256 hash of the files that can start commands: the `.claude` settings, `.mcp.json`, and `config.toml`, `hooks.json` and rules in `.codex`. If one is added or changed, it asks again and says what. Lists of allowed commands do not count, as Claude Code adds to them while you work.
- If a file cannot be read, Margin asks every time.
- A yes in Claude Code itself does not count here. Its `hasTrustDialogAccepted` can be set without the question, by hand or by other apps.

Limits: the hash covers the configuration, not the scripts it calls, and not skills, commands, agents, `CLAUDE.md` or `AGENTS.md`. Trust says that you know where the folder comes from. It does not make its files safe.

## Activity

Source: [ActivityStore.swift](../Sources/Margin/ActivityStore.swift), [Activity.swift](../Sources/MarginCore/Activity.swift)

- **Apps.** Margin counts time from app switches, not by sampling. When an app leaves the front, when you go away (no input for 2 minutes, screen locked or displays asleep) and every 10 minutes, the time since the last count is credited to the front app's bundle id for that hour. Turn it off in settings.
- **Agents.** Margin counts assistant and response entries in the session logs (`~/.claude*/projects`, `~/.codex*/sessions`) per hour for the last 7 days. A cache of read offsets avoids rescanning.

## Where data lives

Source: [Support.swift](../Sources/Margin/Support.swift)

JSON files in `~/Library/Application Support/Margin`: `tasks.json`, `activity.json`, `agent-scan.json`, `accounts.json`, `account-names.json`, `drafts.json`, `reminders.json`, `trusted-folders.json`. A file Margin cannot read is moved aside (`.unreadable-<time>`) instead of overwritten. With `MARGIN_DEMO=1` nothing is read or written there.
