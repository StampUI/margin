# Changelog

All notable changes go here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

## [0.2.0] - 2027-01-01

### Added

- Calendar: the month in the panel. Dots show events in their calendar's color, a gray dot is a task due that day. Click a day to see what is on it, and use the arrows to turn the month. It follows your first day of the week, works from the keyboard and blurs with Today and Tasks. Hide or move it in Settings like any section.

## [0.1.2] - 2027-01-01

### Changed

- When macOS turns off Accessibility for Margin, the clock opens Notification Center again. Margin now opens once by itself and shows how to turn it back on.

## [0.1.1] - 2026-12-31

### Added

- Margin updates itself. Once a day it looks on GitHub for a new version, and the panel says so in one line. You see what is new and decide when to install. Settings has a switch. A copy you built yourself does not check.
- Install with Homebrew: `brew install --cask stampui/tap/margin`.
- The composer asks before the first job in a folder you have not trusted, and names the hooks, MCP servers or plugins it finds there. It asks again when they change. Settings lists the trusted folders, so you can forget them.

### Changed

- If you have 0.1.0, download this version by hand once. From here on, updates arrive in the app.

## [0.1.0] - 2026-12-31

First version.

### Added

- Side panel that opens from the menu bar clock, with an option to open on hover and a shortcut (Option+Shift+Space by default).
- Tasks with hidden steps, quick add (English and Turkish dates), resurfacing of forgotten tasks, focus timer and undo.
- Today: Apple Calendar events and due Apple Reminders, with Join for Zoom, Meet, Teams and Webex.
- AI accounts: Claude Code (several folders), Codex and Antigravity, with quota left and reset time.
- Activity heatmap: Apps and Agents views.
- Composer to run small jobs through Claude Code or Codex, with Read, Edit and Full access.
- Privacy mode: blur the whole panel, a section or one row. Automatic during calls.
- Park text: Option+Shift+X puts away what you are typing in any app and brings it back later, without touching the clipboard.
- Agents waiting for you: Claude Code sessions in any app that stopped to ask.
- Tasks that wait for someone, big tasks that rise early, and turns for forgotten tasks.
- An estimate of when a quota runs out (5-hour, daily or weekly), a pace tick on each quota bar, and dimmed readings once they are older than 30 minutes.
- Meeting ring: in the 15 minutes before a meeting, a thin ring fills around the menu bar icon and closes in green when it starts.
- Day close: from 17:00 with no meetings left, the summary shows tasks closed, focus time and agent steps, with one action to move what is due to tomorrow.
- The whole panel works from the keyboard: arrows, Tab between sections, Return, Space, Ctrl+Return for a row's actions, Cmd+J to join the next meeting, and key hints while Cmd is held. VoiceOver labels, and support for Reduce Motion, Reduce Transparency and Increase Contrast.
- Light and dark appearance, following the Mac by default.
- A first window that explains the clock click and the shortcuts, with a separate, optional Allow for each permission and a visible Open at login switch.
- Optional sync with an Apple Reminders list, for iPhone.
- Sections can be hidden and reordered.

[Unreleased]: https://github.com/StampUI/margin/compare/v0.1.2...HEAD
[0.1.2]: https://github.com/StampUI/margin/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/StampUI/margin/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/StampUI/margin/releases/tag/v0.1.0
