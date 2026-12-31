// One place for links and the primary call to action.
export const site = {
  name: "Margin",
  url: "https://margin.stampui.com",
  title: "Margin: Mac menu bar app for calendar, tasks and AI quota",
  description:
    "Margin is a free, open source Mac app. Click the menu bar clock to see your calendar, tasks, Claude Code and Codex quota, and your week in one panel.",
  repo: "https://github.com/StampUI/margin",
  license: "https://github.com/StampUI/margin/blob/main/LICENSE",
  docs: "https://github.com/StampUI/margin#readme",
  issues: "https://github.com/StampUI/margin/issues/new",
  stampui: "https://stampui.com",
  /** Every release has this file under this name, so the link never changes. */
  download: "https://github.com/StampUI/margin/releases/latest/download/Margin.dmg",
  primary: { label: "Download for Mac", href: "https://github.com/StampUI/margin/releases/latest/download/Margin.dmg", external: false },
  install: [
    "git clone https://github.com/StampUI/margin.git",
    "cd margin",
    "./scripts/build-app.sh --install",
  ],
} as const;
