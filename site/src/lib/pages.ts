import { readFileSync } from "node:fs";
import path from "node:path";
import { site } from "@/config";
import { featuresText } from "./features";
import { macos } from "./project";

/** The day the other apps' facts were last checked at their own sites. Check again, then change it. */
const CHECKED = "31 December 2026";

export type Doc = {
  slug: string;
  /** Page title and heading. */
  title: string;
  heading: string;
  description: string;
  /** The first lines on the page: the short answer. */
  lead: string;
  /** The day the text last changed. Goes into the sitemap. */
  updated: string;
  /** Every ### in the text is a question, so the page also carries FAQPage data. */
  faq?: boolean;
};

/** The reading pages. The text of each one is content/<slug>.md, which also feeds llms-full.txt. Only /features is made from lib/features.ts. */
export const DOCS: Doc[] = [
  {
    slug: "features",
    title: "Margin for Mac: features and keyboard shortcuts",
    heading: "Features and shortcuts",
    description: "Everything Margin for Mac does: quick add, tasks that come back, meetings, AI quota, parking half-written text, privacy blur, and every keyboard shortcut.",
    lead: "Everything Margin does, when it helps, and the keys for it.",
    updated: "2027-01-01",
  },
  {
    slug: "help",
    title: "Margin for Mac help: install, permissions, privacy",
    heading: "Help",
    description: "How to install and remove Margin for Mac, which permissions it asks for, what it reads on your Mac, and what to do if the clock still opens Notification Center.",
    lead: "What Margin is, how to install it, what it reads, and how to remove it.",
    updated: "2027-01-01",
    faq: true,
  },
  {
    slug: "ai-quota",
    title: "See Claude Code and Codex quota on a Mac | Margin",
    heading: "Claude Code and Codex quota on your Mac",
    description: "Check your Claude Code and Codex limits by hand or in one panel behind the menu bar clock: percent left, reset time, and whether you will run out first.",
    lead: "How to see what is left of your limits, with or without Margin, and how Margin reads them.",
    updated: "2027-01-01",
  },
  {
    slug: "end-of-day",
    title: "A free end of day routine for the Mac | Margin",
    heading: "End the day in five minutes",
    description: "From 17:00, Margin for Mac tells you what you got done and moves unfinished tasks to tomorrow with one click. A short daily shutdown routine, free.",
    lead: "In the evening, Margin tells you what you got done. One click moves the rest to tomorrow.",
    updated: "2026-12-31",
  },
  {
    slug: "compare",
    title: "Margin vs Itsycal, Dato, Calendr and CodexBar",
    heading: "Margin and other menu bar apps",
    description: "Seven Mac menu bar apps for calendar, tasks, meetings and AI limits, side by side: Margin, Itsycal, Calendr, Dato, Notion Calendar, MeetingBar and CodexBar.",
    lead: "Margin does a little of several things in one place. If you need only one of them, another app may be the better choice.",
    updated: "2026-12-31",
  },
];

/** The other pages in the sitemap, with the day they last changed. */
export const UPDATED = { "/": "2026-12-31", "/wallpapers": "2026-12-31" };

export const doc = (slug: string) => {
  const found = DOCS.find((d) => d.slug === slug);
  if (!found) throw new Error(`No page ${slug}`);
  return found;
};

export const text = (slug: string) =>
  (slug === "features" ? featuresText() : readFileSync(path.join(process.cwd(), "content", `${slug}.md`), "utf8")).replaceAll("{{macos}}", macos).replaceAll("{{checked}}", CHECKED).trim();

/** Links inside the text start with "/". Outside the site they need the domain. */
export const absolute = (md: string) => md.replaceAll("](/", `](${site.url}/`);
