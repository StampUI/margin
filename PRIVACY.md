# Privacy

Margin has no account, no server, no analytics and no telemetry.

## Network

Margin's own process makes one kind of network request: once a day it reads a small file from its GitHub releases to see if there is a new version, and downloads it from there if you choose to install it. It sends nothing about you or your Mac beyond what any download shows GitHub: your IP address, and Margin's name and version. Turn it off in settings under Updates. A copy you built yourself never does this.

It also starts command line tools you installed yourself, and those talk to their own vendors under your own login:

| Tool | What Margin asks | How often |
| --- | --- | --- |
| `claude` | `claude -p "/usage"`, for quota, once per signed-in Claude Code folder | Quota check |
| `codex` | `codex app-server`, for account and quota | Quota check |
| `agy` | `agy -p "/usage"`, for quota | Quota check |
| `claude` | `claude agents --json`, for sessions waiting for you | Every 30 seconds while you are at the Mac, every 5 minutes while you are away, and when the panel opens. Off in settings |
| `claude` or `codex` | The job you typed in the composer | Only when you send one |

A quota check runs when you open the panel (if the last one is older than 5 minutes), every 15 minutes for the next 2 hours while you are at the Mac, and after a composer job.

A tool that is not installed is never started. What each tool sends is up to its vendor.

To find these tools, Margin reads your `PATH` once per launch by starting your login shell (`$SHELL -lic`) and printing it. Your shell's startup files run as they do in a new terminal window.

## Where data lives

JSON files in `~/Library/Application Support/Margin` (folder mode 700):

| File | Holds |
| --- | --- |
| `tasks.json` | Your tasks and steps |
| `activity.json` | Which app was in front, per hour, for the last days. Local only. Turn it off with the app tracking setting |
| `agent-scan.json` | A cache of agent step counts per hour |
| `accounts.json` | The last quota reading per AI account (email, plan, quota left, reset time) |
| `account-names.json` | Names you gave your accounts |
| `drafts.json` | Text you parked, until you use or delete it. Once put back it goes after an hour |
| `reminders.json` | Which task belongs to which reminder. Only if you turn on the Reminders sync |
| `trusted-folders.json` | Folders you let an agent run in, with the paths and hashes of their agent settings. Forget them in settings |

If a file cannot be read, Margin moves it aside as `<name>.unreadable-<time>` in the same folder instead of overwriting it.

Settings are in the app's normal macOS preferences (`com.stampui.margin`).

## What Margin reads

- **Apple Calendar and Reminders**, only if you allow it. Used to fill Today and Calendar. If you turn on the Reminders sync, your task titles and days are written to a list named Margin, which iCloud may sync to your other devices.
- **Running Claude Code sessions**, by asking `claude agents --json`: the folder and whether it waits for you. Nothing is stored.
- **Other tools' folders**: `~/.claude*/.claude.json` (account email, plan, recent folders and the quota the CLI writes), `~/.claude*/projects` and `~/.codex*/sessions` (counted per hour for the Agents view).
- **Agent settings in the folder of a job**: `.claude`, `.codex` and `.mcp.json` files there and in the folders above, when you send a job, to ask before they can run commands. Only hashes are stored.
- **Which apps use the microphone**, to blur the panel during a call. Only the app names, never the sound. Nothing is stored. Turn it off in settings.
- **The clipboard**, only when you park text or put it back. Margin moves the text through it and restores what was there. Never in the background.
- **The front app**, counted when you switch apps, for the Apps view. Time after 2 minutes without input, or with the screen locked, is not counted.
- **macOS's power log** (`pmset -g log`), only for the times the display turned on and off, to show the week before you installed Margin.

## What Margin does not read

Tokens and credentials. Quota comes from asking each vendor's own CLI (`claude`, `codex`, `agy`). When you send a job from the composer, it runs through your own Claude Code or Codex under your own account.

## Your control

Delete the folder above to remove everything Margin stored. Revoke permissions in System Settings, Privacy and Security.
