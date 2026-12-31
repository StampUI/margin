![Four AI accounts in the Margin panel, each with a bar, the percent left and the reset time](/shots/quota.webp)

## Without any app

For one account you may not need Margin at all.

| Tool | Where the limit is shown |
| --- | --- |
| Claude Code | Type `/usage` in a session |
| Codex | Type `/status` in a session, or open the [usage page](https://chatgpt.com/codex/settings/usage) |
| Antigravity | Run `agy -p "/usage"` |

An app helps when you have more than one tool or account, or when you want to look without stopping your work.

## What Margin shows

- Every signed-in Claude Code account, Codex and Antigravity, those with the most left first.
- For each account, the limit that will stop you first: percent left and time until it resets. Click the row for the others.
- A brighter tick on the bar: where you would be if you used the limit evenly.
- "Runs out around 13:00", when you are using it too fast to reach the reset.
- A dimmed row when the reading is older than 30 minutes.

This is in the panel behind the clock, not as a number in the menu bar.

## How it reads the limits

Margin asks each maker's own command line tool. It does not use browser cookies and never opens a token or password.

| Tool | What Margin runs | Accounts it finds |
| --- | --- | --- |
| Claude Code | `claude -p "/usage"` | Every `~/.claude*` folder you signed in to |
| Codex | `codex app-server` | Every `~/.codex*` folder you signed in to |
| Antigravity | `agy -p "/usage"` | One row for each group of models |

It reads again when you open the panel, if the last reading is older than 5 minutes. After that it reads every 15 minutes for 2 hours while you are at the Mac, then stops until you open it again.

## Two Claude Code accounts on one Mac

Claude Code keeps an account in a folder. Give the second one its own folder and sign in there:

```sh
CLAUDE_CONFIG_DIR=~/.claude-work claude
```

Margin finds the folder by itself, because its name starts with `.claude`. You can rename each account in the panel.

## How "runs out" is worked out

For a 5-hour limit, Margin looks at your last readings. It needs at least three over 25 minutes or more, and a clear rise. It shows a time only if that time is less than 3 hours away and before the reset.

For daily and weekly limits, it compares what you have used with how much of the period has passed. It says nothing during the first fifth of the period. The result is an estimate, not a promise.

## When something else is better

- You use other services too, or want the number in the menu bar all the time: [CodexBar](https://github.com/steipete/CodexBar) lists 120 providers.
- You pay per use with an API key: Margin shows subscription limits, not API costs.

Margin makes sense if you want the limits next to your tasks and calendar. It also shows when a Claude Code session is waiting for your answer. See [the comparison](/compare).
