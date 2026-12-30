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

Settings are in the app's normal macOS preferences.

## What Margin reads

- **Apple Calendar and Reminders**, only if you allow it. Used to fill Today.
- **Other tools' folders**: `~/.claude*/.claude.json` (account email, plan, recent folders and the quota the CLI writes), `~/.claude*/projects` and `~/.codex*/sessions` (counted per hour for the Agents view).
- **The front app**, every 15 seconds while you are active, for the Apps view.
- **macOS's power log** (`pmset -g log`), only for the times the display turned on and off, to show the week before you installed Margin.

## What Margin does not read

Tokens and credentials. Quota comes from asking each vendor's own CLI (`claude`, `codex`, `agy`). When you send a job from the composer, it runs through your own Claude Code or Codex under your own account.

## Your control

Delete the folder above to remove everything Margin stored. Revoke permissions in System Settings, Privacy and Security.
