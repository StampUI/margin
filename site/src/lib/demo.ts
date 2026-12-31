export type Step = { id: string; title: string; done: boolean };
export type Task = {
  id: string;
  title: string;
  steps: Step[];
  done: boolean;
  dueIn: number | null; // days from today, negative is overdue
  idleDays: number; // days since last touched
  waitingOn?: string;
  waitIn?: number; // days until it asks again; out of the list until then
};

let n = 0;
const s = (title: string, done = false): Step => ({ id: `s${++n}`, title, done });

export const demoTasks: Task[] = [
  { id: "t1", title: "Northwind website", steps: [s("Logo", true), s("Landing page"), s("Brand kit")], done: false, dueIn: 0, idleDays: 0 },
  { id: "t2", title: "Logo for Halo", steps: [], done: false, dueIn: null, idleDays: 12 },
  { id: "t3", title: "Conference talk", steps: [s("Outline", true), s("Slides", true), s("Rehearse")], done: false, dueIn: 5, idleDays: 2 },
  { id: "t4", title: "Renew domains", steps: [], done: false, dueIn: 1, idleDays: 1 },
  { id: "t5", title: "Portfolio refresh", steps: [s("Pick projects"), s("Write cases")], done: false, dueIn: null, idleDays: 1 },
  { id: "t6", title: "Try the new camera", steps: [], done: false, dueIn: null, idleDays: 1 },
];

/** Overdue and due today first, then the one task untouched the longest (7+ days), then the rest. */
export function resurface(tasks: Task[]): { list: Task[]; risenId: string | null } {
  const open = tasks.filter((t) => !t.done && !t.waitIn);
  const urgent = open.filter((t) => t.dueIn !== null && t.dueIn <= 0).sort((a, b) => (a.dueIn ?? 0) - (b.dueIn ?? 0));
  const stale = open
    .filter((t) => !urgent.includes(t) && t.idleDays >= 7)
    .sort((a, b) => b.idleDays - a.idleDays)[0];
  const rest = open.filter((t) => !urgent.includes(t) && t !== stale);
  const done = tasks.filter((t) => t.done);
  return { list: [...urgent, ...(stale ? [stale] : []), ...rest, ...done], risenId: stale?.id ?? null };
}

export function dueLabel(dueIn: number | null, today: Date | null): string | null {
  if (dueIn === null) return null;
  if (dueIn < 0) return "Overdue";
  if (dueIn === 0) return "Today";
  if (dueIn === 1) return "Tomorrow";
  if (!today) return `In ${dueIn}d`;
  const d = new Date(today);
  d.setDate(d.getDate() + dueIn);
  if (dueIn < 7) return d.toLocaleDateString("en-US", { weekday: "short" });
  return d.toLocaleDateString("en-US", { month: "short", day: "numeric" });
}

export type Agenda = { id: string; kind: "event" | "reminder"; time: string; end?: string; title: string; color: string; join?: string };

export const demoAgenda: Agenda[] = [
  { id: "a1", kind: "event", time: "10:30", end: "11:00", title: "Design review", color: "#9B8CF0", join: "Meet" },
  { id: "a2", kind: "event", time: "14:00", end: "14:30", title: "Call with Halo", color: "#D97757", join: "Zoom" },
  { id: "a3", kind: "reminder", time: "Today", title: "Send Northwind invoice", color: "#8E9097" },
];

export type Account = {
  id: string;
  provider: "claude" | "codex" | "antigravity";
  name: string;
  plan: string;
  left: number; // 0..1 of the 5 hour window
  resets: string;
};

export const demoAccounts: Account[] = [
  { id: "c1", provider: "claude", name: "alex@northwind.co", plan: "Max 20x", left: 0.88, resets: "3h 24m" },
  { id: "c2", provider: "claude", name: "studio@halo.dev", plan: "Team", left: 0.8, resets: "1h 36m" },
  { id: "x1", provider: "codex", name: "alex@northwind.co", plan: "Plus", left: 0.93, resets: "1h 10m" },
  { id: "g1", provider: "antigravity", name: "Antigravity", plan: "Pro", left: 0.1, resets: "42m" },
];

export const providerColor = { claude: "#D97757", codex: "#5BB98B", antigravity: "#9B8CF0" } as const;
export const providerName = { claude: "Claude Code", codex: "Codex", antigravity: "Antigravity" } as const;

/** Deterministic 7 x 24 grid, shaped like a working week. */
export function weekGrid(seed0: number, scale: number): number[][] {
  let seed = BigInt(seed0);
  const mask = (1n << 64n) - 1n;
  const grid: number[][] = [];
  for (let day = 0; day < 7; day++) {
    const row: number[] = [];
    for (let hour = 0; hour < 24; hour++) {
      seed = (seed * 6364136223846793005n + 1442695040888963407n) & mask;
      const roll = Number(seed >> 40n) / 2 ** 24;
      const shape = hour < 9 ? 0 : hour < 13 ? 0.6 : hour < 19 ? 1 : 0.7;
      row.push(roll > 0.35 && (day < 5 || roll > 0.7) ? roll * shape * scale : 0);
    }
    grid.push(row);
  }
  return grid;
}
