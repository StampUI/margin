# Security

## Supported versions

Margin has no release yet. Until 0.1.0 ships, fixes go to the `main` branch. After that, only the latest release gets security fixes.

## Report a vulnerability

Use GitHub private vulnerability reporting: open the [Security tab](https://github.com/StampUI/margin/security) of the repository and choose **Report a vulnerability**. Please do not open a public issue for a security problem.

Include the macOS version, the Margin version or commit, and steps to reproduce.

## Scope

Margin is a first version and has no released builds yet. Areas worth a close look:

- The clock click handling (Accessibility event tap).
- Running Claude Code or Codex from the composer, with the Read, Edit and Full access levels.
- Reading other tools' folders under `~/.claude*` and `~/.codex*`.

## What Margin does not do

No server, no network calls from its own process, no analytics. The vendor CLIs it starts talk to their vendors; see [PRIVACY.md](PRIVACY.md#network). It does not read tokens or credentials. See [PRIVACY.md](PRIVACY.md) and [docs/how-it-works.md](docs/how-it-works.md).
