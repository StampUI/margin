<div align="center">

<img src=".github/assets/icon.png" width="128" alt="Margin icon">

# Margin

**Click the clock. See your day.**

[Install](#install) · [Quick add](#quick-add) · [How it works](docs/how-it-works.md) · [Privacy](PRIVACY.md) · [Compare](https://margin.stampui.com/compare) · [Changelog](CHANGELOG.md)

![License: MIT](https://img.shields.io/badge/license-MIT-blue) ![macOS 14+](https://img.shields.io/badge/macOS-14%2B-lightgrey)

</div>

<img src=".github/assets/hero.jpg" alt="Margin panel open on the right edge of the screen">

**Margin for Mac is a free, open source menu bar app. Click the clock and a side panel opens with your tasks, today's calendar, what is left of your Claude Code and Codex limits, and your week.** It is for people who work on a Mac all day, above all with coding agents. A menu bar calendar shows events and a quota meter shows limits; Margin puts both next to a task list that brings forgotten tasks back. There is no account, no server and no analytics. It needs macOS 14 or later. [Download it](https://github.com/StampUI/margin/releases/latest/download/Margin.dmg).

<a href="https://margin.stampui.com/#film"><img src=".github/assets/film.jpg" alt="Watch Margin in 22 seconds"></a>

Clicking the menu bar clock normally opens Notification Center. Margin opens its panel on the right edge instead. Hover-to-open is an option. Shift-click still opens Notification Center.

## What it does

<img src=".github/assets/panel.jpg" align="right" width="320" alt="The Margin panel">

- **Summary.** One sentence: meetings and tasks for today.
- **Day close.** From 17:00, once no meetings are left, the sentence becomes the day's result: tasks closed, focus time and agent steps. Below it, one action moves the open tasks due today or earlier to tomorrow.
- **Tasks.** A big task stays one line. Its steps open with the chevron. The ring fills as steps get done.
- **Resurfacing.** Overdue and due-today tasks first. A big task rises early, when it has a step for every working day that is left. Then one task you have not touched for 7+ days, with an age label like `12d`. Forgotten tasks take turns, three days each.
- **Waiting.** Type `waiting Ada: logo feedback friday` and the task leaves the list until Friday, then asks you to follow up.
- **Privacy mode.** Sharing your screen? The eye at the top blurs everything, the eye on a section blurs that section, and a right-click blurs one task, account or meeting. During a call it happens by itself.
- **Park what you are typing.** Halfway through a prompt and something else has to go first? Press Option+Shift+X. The text leaves the field and waits in Margin. Press it again in an empty field and it is back. Your clipboard stays as it was. Terminals can only get text back; very long text needs a selection first.
- **Agents waiting for you.** When a Claude Code session in any app stops to ask something, its folder shows on top of the panel and the menu bar icon turns orange. Click it to go there.
- **Focus timer** on right-click, 25 minutes by default. Undo with Cmd+Z.
- **Today.** Apple Calendar events and due Apple Reminders. A Join button for Zoom, Meet, Teams and Webex links, or Cmd+J. After the day ends, tomorrow.
- **Calendar.** The month at a glance. Dots are events in their calendar's color, a gray dot is a task due that day. Click a day to list it, and turn months with the arrows.
- **Meeting ring.** In the 15 minutes before a meeting, a thin ring fills around the Margin icon in the menu bar. It closes in green when the meeting starts, then goes away. No text, no blinking. An agent waiting for you (orange) comes first.
- **Light.** The glass is lit from inside and follows the time of day.
- **AI accounts.** Every signed-in Claude Code account, Codex and Antigravity, with quota left and reset time. A brighter tick on the bar shows where an even pace would be now. If a quota (5-hour, daily or weekly) will run out early at your current pace, it says when. Readings older than 30 minutes are dimmed.
- **On your iPhone.** Optional. Keeps your tasks in an Apple Reminders list named Margin, so you can add one with Siri. No server.
- **Activity.** 7 days by 24 hours. Apps (time in front, local only) or Agents (Claude Code and Codex steps per hour). The week before you installed it comes from macOS's own display log.
- **Composer.** Pick a folder, an account and an access level, type a small job. You see live status, then the answer. Before the first job in a folder, Margin asks if you trust it.

Sections can be hidden and reordered. The panel follows the light or dark appearance of your Mac, or keeps the one you pick. Everything in it works from the keyboard, see [Shortcuts](#shortcuts).

<br clear="right">

## Install

1. [Download Margin.dmg](https://github.com/StampUI/margin/releases/latest/download/Margin.dmg). It is signed and notarized by Apple.
2. Open it and drag Margin to Applications.
3. Start Margin. It asks for each permission on its own, and you can skip all of them.

Or with Homebrew:

```sh
brew install --cask stampui/tap/margin
```

It needs macOS 14 or later, on Apple silicon or Intel. Margin looks for a new version once a day and lets you decide when to install it. You can turn that off in settings.

### Build from source

You need Xcode 16 or later. The full Xcode app, not only the Command Line Tools.

```sh
git clone https://github.com/StampUI/margin.git
cd margin
./scripts/build-app.sh --install
```

This builds `dist/Margin.app`, copies it to `/Applications` and opens it. Leave out `--install` to only build. Without a certificate of your own the build is ad hoc signed, and macOS ties the Accessibility grant to the signature: after each rebuild, remove Margin from the Accessibility list in System Settings and add it back.

To remove Margin, see [Help](https://margin.stampui.com/help#how-do-i-remove-margin).

## Quick add

Type one line in the task field. Margin makes a task, its steps and a due date.

`Northwind website: logo, landing page, brand kit friday`

| You type | You get |
| --- | --- |
| `Title: step, step, step` | A task with steps (`Title > step, step` also works) |
| `... today`, `... tomorrow` | Due that day |
| `... friday`, `... fri` | Due the next Friday |
| `... in 3 days`, `... in 2 weeks` | Due that far ahead |
| `... next week` | Due in 7 days |
| `waiting Ada: ...`, `bekliyorum Ada: ...` | Hidden until the date, or for 3 working days without one |
| `... yarın`, `... cuma`, `... 3 gün sonra`, `... haftaya` | The same, in Turkish |

The date goes at the end of the line.

## AI accounts

| Service | How it is found | How quota is read |
| --- | --- | --- |
| Claude Code | Every `~/.claude*` folder with a signed-in `.claude.json` | `claude -p "/usage"` |
| Codex | `~/.codex*` folders with an `auth.json`, if `codex` is installed | `codex app-server` |
| Antigravity | The `agy` command, if installed | `agy -p "/usage"` |

Quota shows as 28 thin ticks, with the reset time. Margin asks each vendor's own CLI. It never reads a token or credential. Details in [how it works](docs/how-it-works.md#quota).

## Permissions

On first launch, one window explains the clock click and the two shortcuts. Each permission below has its own **Allow** button, and none is needed to start. The same window has an **Open at login** switch, on by default and applied when you click Start.

| Permission | Why | Optional |
| --- | --- | --- |
| Accessibility | To take over the clock click, and to park text | Yes. Hover and the panel shortcut need none |
| Calendars | Events in Today and Calendar | Yes |
| Reminders | Due reminders in Today, and tasks on your iPhone | Yes |
| Notifications | When an agent finishes | Yes |

## Shortcuts

| Keys | Action |
| --- | --- |
| Click the clock | Open the panel |
| Shift-click the clock | Open Notification Center |
| Option+Shift+Space | Open or close the panel (can be changed or turned off in settings) |
| Option+Shift+X | Park what you are typing. In an empty field, put it back (can be changed or turned off in settings) |

Inside the open panel:

| Keys | Action |
| --- | --- |
| Hold Cmd | Show the keys for what you see |
| Cmd+N | Add a task |
| Cmd+J | Join the next meeting that has a link |
| Cmd+B | Blur everything, or show it again |
| Cmd+P | Keep the panel open |
| Cmd+Z | Undo the last task change, or bring back deleted parked text. In a text field, undo typing |
| Cmd+, | Settings |
| Cmd+W, Esc | Close. Esc ends typing first |
| Up, Down, Home, End | Move between rows |
| Tab, Shift+Tab | Next or previous section |
| Return | The row's main action: open a task's steps, join a meeting, go to a waiting agent, put back parked text |
| Ctrl+Return | All actions for the row, as a menu |
| Space | Complete a task or reminder, tick a step |
| Right, Left | Show or hide a task's steps |
| Delete | Delete a task, step or parked text (Cmd+Z brings it back) |
| F | Start or stop focus on a task |
| Any letter | Start a new task with it |

## Privacy

- No account, no server, no analytics, no telemetry.
- Your data is JSON in `~/Library/Application Support/Margin`.
- Margin never reads a token or credential. Details in [PRIVACY.md](PRIVACY.md).

## Develop

```sh
swift test               # unit tests for MarginCore
MARGIN_DEMO=1 swift run  # sample data, nothing read or written
```

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)

The license covers the code, not the brand. The names Margin and StampUI and their logos are ours. If you publish your own version, give it another name and logo. You may say it is based on Margin.

Updates are installed by [Sparkle](https://sparkle-project.org), under [its own license](packaging/Sparkle-LICENSE.txt).

---

A [StampUI](https://stampui.com) project · [margin.stampui.com](https://margin.stampui.com)
