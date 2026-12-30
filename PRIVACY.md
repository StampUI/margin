# Privacy

Margin has no account, no server, no analytics and no telemetry. It makes no network requests of its own.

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

Settings are in the app's normal macOS preferences.

## What Margin reads

- **Apple Calendar and Reminders**, only if you allow it. Used to fill Today. If you turn on the Reminders sync, your task titles and days are written to a list named Margin, which iCloud may sync to your other devices.
- **Running Claude Code sessions**, by asking `claude agents --json`: the folder and whether it waits for you. Nothing is stored.
- **Other tools' folders**: `~/.claude*/.claude.json` (account email, plan, recent folders and the quota the CLI writes), `~/.claude*/projects` and `~/.codex*/sessions` (counted per hour for the Agents view).
- **Which apps use the microphone**, to blur the panel during a call. Only the app names, never the sound. Nothing is stored. Turn it off in settings.
- **The clipboard**, only when you park text or put it back. Margin moves the text through it and restores what was there. Never in the background.
- **The front app**, every 15 seconds while you are active, for the Apps view.
- **macOS's power log** (`pmset -g log`), only for the times the display turned on and off, to show the week before you installed Margin.

## What Margin does not read

Tokens and credentials. Quota comes from asking each vendor's own CLI (`claude`, `codex`, `agy`). When you send a job from the composer, it runs through your own Claude Code or Codex under your own account.

## Your control

Delete the folder above to remove everything Margin stored. Revoke permissions in System Settings, Privacy and Security.
