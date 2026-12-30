# Contributing

Thanks for helping. Margin is small on purpose, so open an issue before a large change.

## Setup

You need macOS 14+ and Xcode 16+ (Swift 6 toolchain). Install the full Xcode app; the Command Line Tools alone are not enough. Plain `swift build` and `swift test` are all you need, with no extra setup.

```sh
swift build
swift test
MARGIN_DEMO=1 swift run   # sample data, nothing is read from or written to your disk
./scripts/build-app.sh --install
```

`swift test` runs the unit tests in `Tests/MarginCoreTests`. Run one group with `swift test --filter QuickAddTests`. Each ad hoc rebuild of the app needs Accessibility granted again (see the README).

`scripts/release.sh` is for maintainers. It needs a Developer ID certificate; `scripts/release.sh --dry-run` shows what it would check.

## Layout

- `Sources/MarginCore`: logic with no UI (quick add, task order, quota parsers, agent stream parser, activity grid). Covered by tests in `Tests/MarginCoreTests`.
- `Sources/Margin`: the app (SwiftUI and AppKit, stores, clock trigger, agent runner).
- `docs/how-it-works.md`: how the main parts work.

## Pull requests

- Keep one change per pull request.
- Add or update tests for anything in `MarginCore`.
- Run `swift test` before you push.
- Do not add network calls, analytics or telemetry. Do not read tokens or credentials. Quota comes from the vendor's own CLI.
- Writing: plain, short, concrete English. No emoji, no hype words.
- Update [CHANGELOG.md](CHANGELOG.md) under Unreleased.

## Issues

Use the templates. For a security problem, follow [SECURITY.md](SECURITY.md) instead.

By contributing you agree your work is released under the [MIT license](LICENSE). Please follow the [Code of Conduct](CODE_OF_CONDUCT.md).
