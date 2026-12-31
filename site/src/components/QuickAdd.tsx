"use client";

import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from "react";
import { dueLabel } from "@/lib/demo";
import { parseQuickAdd, type Parsed } from "@/lib/quickadd";
import { useReduced } from "@/lib/useReduced";
import { IPlus } from "./panel/icons";
import { Ring } from "./panel/Tasks";
import "./sections-new.css";

/**
 * The app's add field, large, and it works. It plays one line by itself when it is seen:
 * the parts light up as they are typed, and on Return each part travels to its place in the task.
 */

const LINE = "Halo website: logo, brand kit, landing page friday";
/** The played line is written on a Monday, so its Friday reads "Fri". What the visitor types counts from their own day. */
const MONDAY = new Date(2026, 11, 28, 12);
const KEY_MS = 21;

type Row = { id: number; title: string; steps: { title: string; done: boolean }[]; due: string | null; done: boolean };
type Piece = { text: string; kind?: "title" | "step" | "due"; at?: number };

const FIRST: Row = { id: 0, title: "Halo website", steps: [{ title: "logo", done: true }, { title: "brand kit", done: false }, { title: "landing page", done: false }], due: "Fri", done: false };
const OLDER: Row[] = [
  { id: -1, title: "Conference talk", steps: [{ title: "Outline", done: true }, { title: "Slides", done: true }, { title: "Rehearse", done: false }], due: "Tue", done: false },
  { id: -2, title: "Renew domains", steps: [], due: "Tomorrow", done: false },
  { id: -3, title: "Portfolio refresh", steps: [{ title: "Pick projects", done: false }, { title: "Write cases", done: false }], due: null, done: false },
  { id: -4, title: "Try the new camera", steps: [], due: null, done: false },
];

/** True once the middle of the screen reaches the section, false again when it has left the screen. */
export function useSeen(ref: React.RefObject<HTMLElement | null>) {
  const [seen, setSeen] = useState(false);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const reach = new IntersectionObserver(([e]) => e.isIntersecting && setSeen(true), { rootMargin: "-38% 0px -38% 0px" });
    const leave = new IntersectionObserver(([e]) => !e.isIntersecting && setSeen(false));
    reach.observe(el);
    leave.observe(el);
    return () => {
      reach.disconnect();
      leave.disconnect();
    };
  }, [ref]);
  return seen;
}

function dueText(p: Parsed | null, today: Date) {
  if (!p) return null;
  const day = dueLabel(p.waitIn ?? p.dueIn, today);
  return day && p.waitingOn ? `${p.waitingOn} · ${day}` : day;
}

/** The typed line, cut into what the parser understood. */
function pieces(line: string, p: Parsed | null): Piece[] {
  if (!p) return [{ text: line }];
  const out: Piece[] = [];
  let at = 0;
  const take = (text: string, kind: Piece["kind"], n?: number) => {
    const i = line.indexOf(text, at);
    if (i < 0) return;
    if (i > at) out.push({ text: line.slice(at, i) });
    out.push({ text, kind, at: n });
    at = i + text.length;
  };
  if (p.waitingOn) take(p.waitingOn, "due");
  take(p.title, "title");
  p.steps.forEach((s, i) => take(s, "step", i));
  const rest = line.slice(at);
  const day = rest.trim();
  if ((p.dueIn !== null || p.waitIn !== undefined) && /\p{L}/u.test(day)) take(day, "due");
  if (at < line.length) out.push({ text: line.slice(at) });
  return out;
}

export function QuickAdd() {
  const reduce = useReduced();
  const root = useRef<HTMLElement>(null);
  const field = useRef<HTMLTextAreaElement>(null);
  const line = useRef<HTMLDivElement>(null);
  const first = useRef<HTMLLIElement>(null);
  const seen = useSeen(root);
  const [value, setValue] = useState(LINE);
  const [rows, setRows] = useState<Row[]>([FIRST, ...OLDER]);
  const [open, setOpen] = useState<number | null>(0);
  const [press, setPress] = useState(false);
  const [focus, setFocus] = useState(false);
  const [mine, setMine] = useState(false);
  const from = useRef<Map<string, DOMRect> | null>(null);
  const ids = useRef(1);

  const parsed = useMemo(() => parseQuickAdd(value, mine ? new Date() : MONDAY), [value, mine]);
  const due = dueText(parsed, mine ? new Date() : MONDAY);

  const add = useCallback((text: string, today: Date) => {
    const p = parseQuickAdd(text, today);
    if (!p) return;
    from.current = new Map([...(line.current?.querySelectorAll<HTMLElement>("[data-part]") ?? [])].map((e) => [e.dataset.part!, e.getBoundingClientRect()]));
    const id = ids.current++;
    setRows((r) => [{ id, title: p.title, steps: p.steps.map((title) => ({ title, done: false })), due: dueText(p, today), done: false }, ...r]);
    setOpen(id);
    setValue("");
  }, []);

  // Each part of the line travels to its place in the new row.
  useLayoutEffect(() => {
    const parts = from.current;
    from.current = null;
    if (!parts || !first.current || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const li = first.current;
    li.parentElement?.querySelectorAll<HTMLElement>(":scope > li:not(:first-child)").forEach((el) =>
      el.animate([{ transform: `translateY(${-li.offsetHeight}px)` }, { transform: "none" }], { duration: 420, easing: "cubic-bezier(.22,1,.36,1)" }),
    );
    li.querySelectorAll<HTMLElement>("[data-quiet]").forEach((el) => el.animate([{ opacity: 0, transform: "scale(.6)" }, { opacity: 1, transform: "none" }], { duration: 260, delay: 220, easing: "ease-out", fill: "backwards" }));
    li.querySelectorAll<HTMLElement>("[data-part]").forEach((el, i) => {
      const a = parts.get(el.dataset.part!), b = el.getBoundingClientRect();
      if (!a) return;
      const size = Math.min(2, a.height / b.height);
      el.animate(
        [
          { transform: `translate(${a.left - b.left}px, ${a.top - b.top}px) scale(${size})`, color: getComputedStyle(el).getPropertyValue("--from") },
          { transform: "none" },
        ],
        { duration: 520, delay: i * 28, easing: "cubic-bezier(.3,.9,.3,1)", fill: "backwards" },
      );
    });
  }, [rows]);

  // Plays when it is seen, from the start each time, until the visitor takes over.
  useEffect(() => {
    // Asked here too: on the first client render `reduce` is not known yet, and the finished picture must stay.
    if (reduce || mine || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    setValue("");
    setPress(false);
    setRows(OLDER);
    setOpen(null);
    if (!seen) return;
    const timers: number[] = [];
    const at = (ms: number, run: () => void) => void timers.push(window.setTimeout(run, ms));
    const start = 260;
    for (let i = 1; i <= LINE.length; i++) at(start + i * KEY_MS, () => setValue(LINE.slice(0, i)));
    const enter = start + LINE.length * KEY_MS + 420;
    at(enter, () => setPress(true));
    at(enter + 90, () => add(LINE, MONDAY));
    at(enter + 240, () => setPress(false));
    at(enter + 1250, () => setRows((r) => r.map((t, i) => (i ? t : { ...t, steps: t.steps.map((s, n) => (n ? s : { ...s, done: true })) }))));
    return () => timers.forEach(clearTimeout);
  }, [seen, reduce, mine, add]);

  const take = () => {
    setFocus(true);
    if (mine) return;
    setMine(true);
    // Hand over a clean field. If the line was still being typed, it stays the visitor's to finish.
    if (reduce || rows[0]?.title === FIRST.title) setValue("");
  };
  const submit = () => {
    if (!parsed) return;
    setPress(true);
    window.setTimeout(() => setPress(false), 160);
    add(value, new Date());
  };
  const own = () => {
    if (!mine) setMine(true);
  };
  const tick = (id: number, n: number) => {
    own();
    setRows((all) =>
      all.map((t) => {
        if (t.id !== id) return t;
        const steps = t.steps.map((s, i) => (i === n ? { ...s, done: !s.done } : s));
        return { ...t, steps, done: steps.every((s) => s.done) };
      }),
    );
  };
  const finish = (id: number) => {
    own();
    setRows((all) => all.map((t) => (t.id === id ? { ...t, done: !t.done, steps: t.steps.map((s) => ({ ...s, done: !t.done })) } : t)));
  };

  return (
    <section ref={root} id="quick-add" aria-labelledby="quick-add-title" className="qa">
      <div aria-hidden className="qa-light" />
      <div className="qa-words">
        <h2 id="quick-add-title" className="text-balance text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px] 3xl:text-[60px]">
          One line <span className="text-white/55">becomes a task.</span>
        </h2>
        <p className="mx-auto mt-5 max-w-[470px] text-balance text-[16px] leading-[1.6] text-white/70">Name it, list the steps, write the day at the end.</p>
      </div>

      <div className="qa-panel panel">
        <div aria-hidden className="grain absolute inset-0" />
        <div className="qa-body" data-chips={(parsed && (parsed.steps.length > 0 || due)) || undefined}>
          <p className="qa-head">
            Tasks <span>{rows.filter((r) => !r.done).length}</span>
          </p>
          <form
            className="qa-add"
            data-focus={focus || undefined}
            onSubmit={(e) => {
              e.preventDefault();
              submit();
            }}
            onClick={() => field.current?.focus()}
          >
            <IPlus size={18} className="qa-plus" />
            <div className="qa-field">
              <div ref={line} aria-hidden className="qa-line">
                {pieces(value, parsed).map((p, i) => (
                  <span key={i} data-kind={p.kind} data-part={p.kind && `${p.kind}${p.at ?? ""}`}>
                    {p.text}
                  </span>
                ))}
                {!mine && !reduce && <i className="qa-caret" data-idle={!value || undefined} />}
                {"\u200b"}
              </div>
              <textarea
                ref={field}
                rows={1}
                value={value}
                aria-label="Add a task"
                placeholder={focus ? "Website: logo, landing page friday" : "Add a task"}
                spellCheck={false}
                autoComplete="off"
                enterKeyHint="done"
                onFocus={take}
                onBlur={() => setFocus(false)}
                onChange={(e) => {
                  own();
                  setValue(e.target.value.replace(/\n/g, " "));
                }}
                onKeyDown={(e) => {
                  if (e.key !== "Enter" || e.nativeEvent.isComposing) return;
                  e.preventDefault();
                  submit();
                }}
              />
            </div>
            <button type="submit" className="qa-return" aria-label="Add" data-ready={parsed ? true : undefined} onMouseDown={(e) => e.preventDefault()}>
              <span className="cap" data-on={press || undefined}>
                <span>return</span>
              </span>
            </button>
          </form>
          <div className="qa-chips" aria-live="polite">
            {parsed && parsed.steps.length > 0 && (
              <span>
                <svg viewBox="0 0 16 16" aria-hidden>
                  <path d="M6 4h7.5M6 8h7.5M6 12h7.5M2.8 4h.01M2.8 8h.01M2.8 12h.01" />
                </svg>
                {parsed.steps.length} {parsed.steps.length === 1 ? "step" : "steps"}
              </span>
            )}
            {due && (
              <span>
                <svg viewBox="0 0 16 16" aria-hidden>
                  <path d={parsed?.waitingOn ? "M4.5 2.5h7M4.5 13.5h7M5.5 2.5v2.2L8 8l2.5-3.3V2.5M5.5 13.5v-2.2L8 8l2.5 3.3v2.2" : "M2.5 6.5h11M5.5 2v3M10.5 2v3M4.5 3.5h7a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2h-7a2 2 0 0 1-2-2v-6a2 2 0 0 1 2-2z"} />
                </svg>
                {due}
              </span>
            )}
          </div>

          <ul className="qa-rows">
            {rows.slice(0, 6).map((t, i) => {
              const done = t.steps.filter((s) => s.done).length;
              const on = open === t.id && t.steps.length > 0;
              return (
                <li key={t.id} ref={i === 0 ? first : undefined} data-open={on || undefined} data-done={t.done || undefined}>
                  <div className="qa-row">
                    <button type="button" className="qa-ring" data-quiet onClick={() => finish(t.id)} aria-pressed={t.done} aria-label={`${t.done ? "Reopen" : "Finish"} ${t.title}`}>
                      <Ring progress={t.steps.length ? done / t.steps.length : 0} done={t.done} size={18} />
                    </button>
                    <button type="button" className="qa-name" disabled={!t.steps.length} aria-expanded={t.steps.length ? on : undefined} onClick={() => { own(); setOpen(on ? null : t.id); }}>
                      <b data-part="title">{t.title}</b>
                      {t.due && <span className="qa-due" data-part="due">{t.due}</span>}
                      {t.steps.length > 0 && (
                        <svg className="qa-chev" data-quiet viewBox="0 0 16 16" aria-hidden>
                          <path d="M6 4l4 4-4 4" />
                        </svg>
                      )}
                    </button>
                  </div>
                  {on && (
                    <ul className="qa-steps">
                      {t.steps.map((s, n) => (
                        <li key={n}>
                          <button type="button" onClick={() => tick(t.id, n)} aria-pressed={s.done}>
                            <span data-quiet>
                              <Ring progress={0} done={s.done} size={14} />
                            </span>
                            <span data-part={`step${n}`} data-done={s.done || undefined}>{s.title}</span>
                          </button>
                        </li>
                      ))}
                    </ul>
                  )}
                </li>
              );
            })}
          </ul>
        </div>
      </div>
    </section>
  );
}
