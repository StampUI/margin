# Security

## Supported versions

Only the latest release gets security fixes. They land on the `main` branch first.

## Report a vulnerability

Use GitHub private vulnerability reporting: open the [Security tab](https://github.com/StampUI/margin/security) of the repository and choose **Report a vulnerability**. Please do not open a public issue for a security problem.

Include the macOS version, the Margin version or commit, and steps to reproduce.

## Scope

Margin is young. Areas worth a close look:

- The clock click handling (Accessibility event tap).
- Running Claude Code or Codex from the composer, with the Read, Edit and Full access levels.
- The question before a job in a folder that is not trusted ([Trust.swift](Sources/MarginCore/Trust.swift)). A way to start a job without it, or to add hooks or MCP servers to a trusted folder without a new question, is a security problem. See [what it covers](docs/how-it-works.md#trusted-folders).
- Updates. Margin installs only a disk image signed with our update key ([sparkle.pub](packaging/sparkle.pub)), through [Sparkle](https://sparkle-project.org).
- Reading other tools' folders under `~/.claude*` and `~/.codex*`.

## What Margin does not do

No server and no analytics. The only network call from its own process is the daily look for a new version. The vendor CLIs it starts talk to their vendors; see [PRIVACY.md](PRIVACY.md#network). It does not read tokens or credentials. See [PRIVACY.md](PRIVACY.md) and [docs/how-it-works.md](docs/how-it-works.md).
