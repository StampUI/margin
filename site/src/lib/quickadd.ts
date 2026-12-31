// A TypeScript port of Sources/MarginCore/QuickAdd.swift.
//   "Studio website: logo, brand kit, landing page friday"
//    title            steps                         due
//   "waiting Ada: logo feedback friday"
//            who  title         comes back
export type Parsed = { title: string; steps: string[]; dueIn: number | null; waitingOn?: string; waitIn?: number };

const weekdays: Record<string, number> = {
  sunday: 0, monday: 1, tuesday: 2, wednesday: 3, thursday: 4, friday: 5, saturday: 6,
  sun: 0, mon: 1, tue: 2, wed: 3, thu: 4, fri: 5, sat: 6,
  pazar: 0, pazartesi: 1, "salı": 2, "çarşamba": 3, "perşembe": 4, cuma: 5, cumartesi: 6,
};
const units: Record<string, number> = {
  day: 1, days: 1, week: 7, weeks: 7, month: 30, months: 30, "gün": 1, hafta: 7, ay: 30,
};

/** Short forms that are also ordinary English words. They only count after "on" or "by". */
const needsConnector = ["sun", "sat", "mon", "wed"];

function trailingDate(text: string, today: Date): { dueIn: number; rest: string } | null {
  const words = text.split(/\s+/).filter(Boolean);
  const lower = words.map((w) => w.toLocaleLowerCase("tr"));
  const result = (days: number, count: number) => {
    if (words.length <= count) return null;
    const rest = words.slice(0, words.length - count).join(" ").replace(/^[\s,]+|[\s,]+$/g, "");
    return rest ? { dueIn: days, rest } : null;
  };
  const last = lower[lower.length - 1];
  if (!last) return null;
  if (lower.length > 3) {
    const [a, b, c] = lower.slice(-3);
    if (a === "in" && /^\d+$/.test(b) && units[c]) return result(Number(b) * units[c], 3);
    if (/^\d+$/.test(a) && units[b] && c === "sonra") return result(Number(a) * units[b], 3);
  }
  if (lower.length > 2) {
    const tail = lower.slice(-2).join(" ");
    if (tail === "next week" || tail === "haftaya bugün") return result(7, 2);
  }
  if (last === "today" || last === "bugün") return result(0, 1);
  if (last === "tomorrow" || last === "yarın") return result(1, 1);
  if (last === "haftaya") return result(7, 1);
  if (Object.hasOwn(weekdays, last)) {
    const connector = lower.length > 1 && ["on", "by"].includes(lower[lower.length - 2]);
    if (needsConnector.includes(last) && !connector) return null;
    const ahead = (weekdays[last] - today.getDay() + 7) % 7;
    return result(ahead === 0 ? 7 : ahead, connector ? 2 : 1);
  }
  return null;
}

/** "waiting Ada: logo", "waiting for Ada: logo", "bekliyorum Ada: logo". Only with a colon, so "Waiting room" stays a title. */
function waiting(text: string): { who: string; title: string } | null {
  const colon = text.indexOf(": ");
  if (colon < 0) return null;
  const words = text.slice(0, colon).split(" ").filter(Boolean);
  const title = text.slice(colon + 2).trim();
  if (!title || !["waiting", "wait", "bekliyorum", "bekle"].includes(words[0]?.toLowerCase())) return null;
  words.shift();
  if (["for", "on"].includes(words[0]?.toLowerCase())) words.shift();
  return words.length >= 1 && words.length <= 3 ? { who: words.join(" "), title } : null;
}

/** Calendar days until `count` working days have passed. */
function workingDays(count: number, today: Date) {
  let days = 0;
  for (let left = count; left > 0; ) if (![0, 6].includes((today.getDay() + ++days) % 7)) left--;
  return days;
}

/** "Re: invoice" is a subject line, not a task with a step. */
const MAIL = ["re", "fwd", "fw", "aw", "wg", "ynt", "ilt"];

export function parseQuickAdd(input: string, today = new Date()): Parsed | null {
  let text = input.trim();
  if (!text) return null;
  let dueIn: number | null = null;
  const hit = trailingDate(text, today);
  if (hit) {
    dueIn = hit.dueIn;
    text = hit.rest;
  }
  const wait = waiting(text);
  if (wait) return { title: wait.title, steps: [], dueIn: null, waitingOn: wait.who, waitIn: dueIn ?? workingDays(3, today) };
  let title = text;
  let steps: string[] = [];
  const sep = text.indexOf(": ") >= 0 ? { at: text.indexOf(": "), len: 2 } : text.indexOf(" > ") >= 0 ? { at: text.indexOf(" > "), len: 3 } : null;
  if (sep) {
    const head = text.slice(0, sep.at).trim();
    const tail = text.slice(sep.at + sep.len).split(",").map((s) => s.trim()).filter(Boolean);
    const time = /\d$/.test(head) && /^\d/.test(text.slice(sep.at + sep.len));
    if (head && tail.length && !MAIL.includes(head.toLowerCase()) && !time) {
      title = head;
      steps = tail;
    }
  }
  return { title, steps, dueIn };
}
