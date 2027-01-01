/**
 * Every feature, shortcut and quick add phrase, once. The home page, /features, llms-full.txt and the schema all read from here.
 * /features shows only the few words in `moment` and `small`. The full texts go to llms-full.txt and the schema.
 * Say only what the code in ../Sources does. When the app changes, change it here and set `updated` in pages.ts.
 */

export type Permission = "Accessibility" | "Calendars" | "Reminders" | "Notifications";
export type Feature = {
  name: string;
  /** One or two plain sentences: what it does, and when it helps. `code` and [links](/x) work. */
  text: string;
  /** What macOS asks for. Left out when it needs nothing. */
  needs?: Permission[];
  /** In the short list on /features: a name and at most six words. */
  small?: { name: string; text: string; id?: string; href?: string };
};
/** One picture on /features: a title of 2 to 5 words and one sentence of at most 12. */
export type Moment = { title: string; line: string };
export type Group = { id: string; title: string; moment?: Moment; features: Feature[] };

/** The top of /features, over the picture of the clock. */
export const OPEN: Moment = { title: "Margin opens from the clock", line: "One click shows your tasks, meetings and AI limits." };

export const GROUPS: Group[] = [
  {
    id: "capture",
    title: "Open it, add a task",
    moment: { title: "One line becomes a task", line: "Write the day at the end. Margin sets it." },
    features: [
      { name: "Click the clock", text: "The panel opens on the right edge of the screen. Shift-click still opens Notification Center.", needs: ["Accessibility"] },
      { name: "Or do not click", text: "Press Option+Shift+Space, click Margin's own menu bar icon, or turn on hover in settings." },
      { name: "Quick add", text: "One line becomes a task with steps and a day. With the panel open, just start typing." },
      { name: "Steps", text: "A big task stays one line. Its steps open below it, and the ring fills as you tick them." },
      { name: "Undo", text: "Ticked the wrong one? Cmd+Z takes back the last change to your tasks.", small: { name: "Undo", text: "Cmd Z takes it back." } },
    ],
  },
  {
    id: "remember",
    title: "Not forgetting",
    moment: { title: "Forgotten tasks come back", line: "After 7 quiet days, an old task moves up again." },
    features: [
      { name: "Forgotten tasks come back", text: "What is late or due today comes first. Below it, one task you have not touched for 7 days returns with its age. Forgotten tasks take turns, three days each." },
      { name: "Big tasks rise early", text: "A task moves up when it has a step for every working day that is left, not on the last evening." },
      { name: "Waiting for someone", text: "Type `waiting Ada: logo feedback friday`. The task leaves the list, and on Friday it asks you to follow up.", small: { name: "Waiting for someone", text: "Reminds you to follow up." } },
    ],
  },
  {
    id: "today",
    title: "Today and meetings",
    moment: { title: "Your day, your next call", line: "Join Zoom, Meet, Teams or Webex with one click." },
    features: [
      { name: "The day in one sentence", text: "The first line says how many meetings and tasks are left, and what starts within the hour." },
      { name: "Today", text: "Events from Apple Calendar and reminders that are due. When today is over, you see tomorrow.", needs: ["Calendars", "Reminders"] },
      { name: "Calendar", text: "The month in the panel. Dots are events in their calendar's color, a gray dot is a task due that day. Click a day to see what is on it.", needs: ["Calendars"], small: { name: "Calendar", text: "The month. Click a day." } },
      { name: "Join", text: "Open the next Zoom, Meet, Teams or Webex call from its row, or with Cmd+J.", needs: ["Calendars"] },
      { name: "Meeting ring", text: "In the 15 minutes before a meeting, a thin ring fills around the menu bar icon. It closes in green when the meeting starts.", needs: ["Calendars"] },
      { name: "Day close", text: "From 17:00, with no meetings left, the first line says what you got done. One click moves the rest to tomorrow. [More on this](/end-of-day)", small: { name: "Day close", text: "One click moves leftovers to tomorrow.", href: "/end-of-day" } },
    ],
  },
  {
    id: "agents",
    title: "AI accounts and agents",
    moment: { title: "Your AI at a glance", line: "See what is left, and which agent needs an answer." },
    features: [
      { name: "What is left", text: "Every signed-in Claude Code account, Codex and Antigravity, with quota left and reset time. Margin asks each maker's own tool and never reads a token. [How it works](/ai-quota)" },
      { name: "Before you run out", text: "If a limit will end early at your pace, the row says when. A brighter tick shows where an even pace would be." },
      { name: "Agents waiting for you", text: "When a Claude Code session in any app stops to ask, its folder shows at the top and the menu bar icon turns orange. Click it to go there." },
      { name: "Small jobs", text: "Pick a folder, an account and what the agent may do, and type the job. Claude Code or Codex runs it, and you see the answer in the panel. If the panel is closed, a banner tells you.", needs: ["Notifications"], small: { name: "Small jobs", text: "Hand one to Claude or Codex." } },
    ],
  },
  {
    id: "park",
    title: "Parking text",
    moment: { title: "Park what you are typing", line: "Three keys put it aside. The same three bring it back." },
    features: [
      { name: "Put it aside", text: "Option+Shift+X takes what you are typing out of the field and keeps it in Margin. In an empty field, the same keys put it back.", needs: ["Accessibility"] },
      { name: "Or from the panel", text: "Click parked text to put it back where the cursor is. Right-click it to copy it or make it a task." },
      { name: "Where it differs", text: "A terminal has no Cut, so there you can only put text back. In a very long text, or an editor like Google Docs, select the part first." },
    ],
  },
  {
    id: "privacy",
    title: "Privacy",
    moment: { title: "Private while you share", line: "On a call, Margin blurs by itself. Or press Cmd B." },
    features: [
      { name: "Blur", text: "Sharing your screen? The eye at the top blurs everything, the eye on a section blurs that section, and a right-click blurs one row." },
      { name: "Blur during calls", text: "When a call app or a browser uses the microphone, the panel blurs by itself until the call ends. It needs macOS 14.2 and no permission." },
      { name: "On your Mac", text: "No account, no server, no analytics. Your data is a folder of files, and settings has a button that opens it." },
    ],
  },
  {
    id: "focus",
    title: "Focus and activity",
    features: [
      { name: "Focus timer", text: "Right-click a task, or press F on it, for 25 minutes on one thing. Settings has 15 to 90. A banner tells you when it is over.", needs: ["Notifications"], small: { name: "Focus timer", text: "25 minutes on one task.", id: "focus" } },
      { name: "Your week", text: "Seven days by 24 hours. Apps shows the time you spent in each app, and you can turn it off. Agents shows Claude Code and Codex steps.", small: { name: "Your week", text: "See where your hours went." } },
      { name: "The first week", text: "Until Margin has a week of its own, the hours before it come from your Mac's record of when the display was on." },
    ],
  },
  {
    id: "iphone",
    title: "On your iPhone",
    features: [
      { name: "Through Apple Reminders", text: "Turn on the sync, and your tasks also live in a Reminders list named Margin. iCloud carries it to the phone.", needs: ["Reminders"], small: { name: "On your iPhone", text: "Through Apple Reminders.", id: "iphone" } },
      { name: "Add and tick off", text: "Add a task with Siri, or tick one off on the way. The quick add line works there too." },
      { name: "What stays on the Mac", text: "Steps do, because Apple gives apps no access to them. There is no iPhone app." },
    ],
  },
  {
    id: "look",
    title: "Appearance",
    features: [
      { name: "Light", text: "The glass is lit from inside and follows the time of day. Settings has a slider for the glass and one for the light." },
      { name: "Light or dark", text: "The panel follows your Mac, or keeps the one you pick.", small: { name: "Light or dark", text: "Follows your Mac.", id: "look" } },
      { name: "Your order", text: "Hide the sections you do not use, and move the others up or down." },
    ],
  },
];

export const SMALL = GROUPS.flatMap((g) => g.features.flatMap((f) => f.small ?? []));

/** What each permission is for. None is needed to start. */
export const PERMISSIONS: Record<Permission, string> = {
  Accessibility: "for the clock click and parking text",
  Calendars: "for your events",
  Reminders: "for due reminders and the iPhone sync",
  Notifications: "for when an agent or a focus timer is done",
};

/** A key as it is printed: the sign on the cap and the word people say. */
export const KEYS = {
  alt: ["⌥", "Option"], shift: ["⇧", "Shift"], ctrl: ["⌃", "Ctrl"], meta: ["⌘", "Cmd"],
  space: ["Space", "Space"], enter: ["↩", "Return"], esc: ["Esc", "Esc"], tab: ["⇥", "Tab"], del: ["⌫", "Delete"],
  up: ["↑", "Up"], down: ["↓", "Down"], left: ["←", "Left"], right: ["→", "Right"], home: ["Home", "Home"], end: ["End", "End"],
  b: ["B", "B"], f: ["F", "F"], j: ["J", "J"], n: ["N", "N"], p: ["P", "P"], w: ["W", "W"], x: ["X", "X"], z: ["Z", "Z"], comma: [",", ","],
} as const satisfies Record<string, readonly [string, string]>;
export type Key = keyof typeof KEYS;

export type Shortcut = {
  /** Each entry is one way to do it; the keys inside are pressed together. */
  keys: Key[][];
  /** For what is not a key press. */
  words?: string;
  text: string;
  /** Works in any app. The others need the open panel. */
  global?: boolean;
  /** On the home page, with these few words. They pair up by column there, two and two. */
  daily?: string;
};

export const PARK: Key[] = ["alt", "shift", "x"];

export const SHORTCUTS: Shortcut[] = [
  { global: true, keys: [], words: "Click the clock", text: "Open the panel" },
  { global: true, keys: [], words: "Shift-click the clock", text: "Open Notification Center" },
  { global: true, keys: [["alt", "shift", "space"]], text: "Open or close the panel", daily: "Open or close" },
  { global: true, keys: [PARK], text: "Park what you are typing. In an empty field, put it back" },
  { keys: [["esc"], ["meta", "w"]], text: "Close. Esc ends typing first", daily: "Close" },
  { keys: [["meta"]], words: "Hold", text: "Show the keys for what you see" },
  { keys: [["meta", "n"]], text: "Add a task", daily: "Add a task" },
  { keys: [["meta", "j"]], text: "Join the next meeting that has a link", daily: "Join the next call" },
  { keys: [["meta", "b"]], text: "Blur everything, or show it again", daily: "Blur everything" },
  { keys: [["meta", "p"]], text: "Keep the panel open" },
  { keys: [["meta", "z"]], text: "Undo the last task change, or bring back deleted parked text", daily: "Undo" },
  { keys: [["meta", "comma"]], text: "Settings" },
  { keys: [["up"], ["down"], ["home"], ["end"]], text: "Move between rows" },
  { keys: [["tab"], ["shift", "tab"]], text: "Next or previous section" },
  { keys: [["enter"]], text: "The row's main action: open steps, join a meeting, go to a waiting agent, put back parked text" },
  { keys: [["ctrl", "enter"]], text: "All actions for the row, as a menu" },
  { keys: [["space"]], text: "Complete a task or reminder, tick a step", daily: "Tick it off" },
  { keys: [["right"], ["left"]], text: "Show or hide a task's steps" },
  { keys: [["del"]], text: "Delete a task, step or parked text" },
  { keys: [["f"]], text: "Start or stop focus on a task", daily: "Focus on a task" },
  { keys: [], words: "Any letter", text: "Start a new task with it" },
];
export const DAILY = SHORTCUTS.filter((s) => s.daily);

/** What the quick add line understands. The day goes at the end of the line. */
export const PHRASES: { type: string[]; get: string }[] = [
  { type: ["Title: step, step, step", "Title > step, step"], get: "A task with steps" },
  { type: ["... today", "... tomorrow"], get: "Due that day" },
  { type: ["... friday", "... fri"], get: "Due the next Friday" },
  { type: ["... in 3 days", "... in 2 weeks"], get: "Due that far ahead" },
  { type: ["... next week"], get: "Due in 7 days" },
  { type: ["waiting Ada: ...", "bekliyorum Ada: ..."], get: "Hidden until the day, or for 3 working days without one" },
  { type: ["... yarın", "... cuma", "... 3 gün sonra", "... haftaya"], get: "The same, in Turkish" },
];

export const spoken = (keys: Key[]) => keys.map((k) => KEYS[k][1]).join("+");
export const label = (s: Shortcut) => [s.words, s.keys.map(spoken).join(", ")].filter(Boolean).join(" ");
export const needsText = (needs: Permission[]) => `Needs ${needs.join(" and ")}`;

const table = (list: Shortcut[]) => ["| Keys | What they do |", "| --- | --- |", ...list.map((s) => `| ${label(s)} | ${s.text} |`)].join("\n");

/** The page as plain text, for llms-full.txt. */
export const featuresText = () =>
  [
    ...GROUPS.flatMap((g) => [`## ${g.title}`, g.features.map((f) => `- **${f.name}.** ${f.text}${f.needs ? ` (${needsText(f.needs)}.)` : ""}`).join("\n")]),
    "## Permissions",
    "None is needed to start. macOS asks for each one on its own.",
    Object.entries(PERMISSIONS).map(([name, why]) => `- **${name}**, ${why}`).join("\n"),
    "## Shortcuts",
    "In any app:",
    table(SHORTCUTS.filter((s) => s.global)),
    "In the open panel:",
    table(SHORTCUTS.filter((s) => !s.global)),
    "The keys that open the panel and the keys that park text can be changed or turned off in settings.",
    "## Quick add phrases",
    ["| You type | You get |", "| --- | --- |", ...PHRASES.map((p) => `| ${p.type.map((t) => `\`${t}\``).join(", ")} | ${p.get} |`)].join("\n"),
    "The day goes at the end of the line.",
  ].join("\n\n");
