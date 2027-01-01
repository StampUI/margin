import { site } from "@/config";
import { absolute, DOCS, text } from "./pages";
import { macos } from "./project";

const intro = `# Margin for Mac

> Margin for Mac is a free, open source (MIT) menu bar app for macOS ${macos} or later. Click the clock in the menu bar and a side panel opens with your tasks, today's events, a month calendar, what is left of your Claude Code, Codex and Antigravity limits, and your week. No account, no server, no analytics.

- For: people who work on a Mac all day and want tasks, calendar and AI limits in one place, above all if they use coding agents.
- Install: download ${site.download}, signed and notarized by Apple, for Apple silicon and Intel. Or build it from source with Xcode 16 or later: \`${site.install.join(" && ")}\`
- Click the clock to open it. Shift-click still opens Notification Center. A shortcut (Option+Shift+Space) and hover work without any permission.
- Not in it: a month view, creating events, an iPhone app, team sharing.
- Another app is better if you only want AI limits (CodexBar), only a small calendar (Itsycal, Calendr), or only help to join calls (MeetingBar).
- Made by StampUI: ${site.stampui}`;

/** The short file: what Margin is, and where to read more. */
export const llms = `${intro}

## Pages

- [Home](${site.url}/): a panel you can try in the browser, with sample data
${DOCS.map((d) => `- [${d.heading}](${site.url}/${d.slug}): ${d.lead}`).join("\n")}
- [Wallpapers](${site.url}/wallpapers): six free wallpapers in 4K, for Mac and phone
- [All pages in one file](${site.url}/llms-full.txt)

## Source

- [Code and README](${site.repo})
- [How it works](${site.repo}/blob/main/docs/how-it-works.md): how the clock click, the limits and the task order work
- [Privacy](${site.repo}/blob/main/PRIVACY.md): every file it reads and every tool it starts
`;

/** The long file: the same words as the pages. Headings move one level down, code blocks stay as they are. */
export const llmsFull = `${intro}

${DOCS.map((d) => {
  const body = absolute(text(d.slug)).replace(/^(#{2,3}) /gm, "#$1 ");
  return `## ${d.heading}\n\nSource: ${site.url}/${d.slug} (updated ${d.updated})\n\n${d.lead}\n\n${body}`;
}).join("\n\n")}
`;
