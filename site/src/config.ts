// One place for links and the primary call to action.
// When a public build exists, switch `primary` to the download:
//   primary: { label: "Download for Mac", href: "https://github.com/StampUI/margin/releases/latest" }
export const site = {
  name: "Margin",
  url: "https://margin.stampui.com",
  title: "Margin: click the clock, see your day",
  description:
    "Margin is a free, open source Mac app. Click the menu bar clock and a glass panel opens with your tasks, calendar, AI quota and week.",
  repo: "https://github.com/StampUI/margin",
  license: "https://github.com/StampUI/margin/blob/main/LICENSE",
  docs: "https://github.com/StampUI/margin#readme",
  issues: "https://github.com/StampUI/margin/issues/new",
  stampui: "https://stampui.com",
  primary: { label: "View on GitHub", href: "https://github.com/StampUI/margin", external: true },
  install: [
    "git clone https://github.com/StampUI/margin.git",
    "cd margin",
    "./scripts/build-app.sh --install",
  ],
} as const;
