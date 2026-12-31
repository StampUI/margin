"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { weekGrid } from "@/lib/demo";
import { useReduced } from "@/lib/useReduced";
import { ICheck } from "./panel/icons";
import { Ring } from "./panel/Tasks";
import { useToday } from "./panel/state";
import { useSeen } from "./QuickAdd";
import "./sections-new.css";

/**
 * The evening. The first line of the panel turns into the day's result (DayClose.swift), one click moves what is
 * still due to tomorrow, and "Undo" brings it back. Beside it, the week as ActivityView.swift draws it.
 */

/** Rows stand on slots, so a move is a transform and nothing is laid out again. */
const ITEMS = [
  { id: "brand", title: "Send the brand kit", done: true, at: [1, 1] },
  { id: "talk", title: "Conference talk", done: true, at: [2, 2] },
  { id: "site", title: "Northwind website", progress: 1 / 3, at: [3, 5] },
  { id: "invoice", title: "Update invoices", progress: 0, at: [4, 6] },
] as const;

const HOUR_NOW = 19;
const LEVEL = [0, 0.32, 0.52, 0.76, 1];

/** Seven days that end today, with quiet weekends. Minutes per hour for apps, steps for agents. */
function week(kind: "apps" | "agents", today: number) {
  const base = kind === "apps" ? weekGrid(4, 60) : weekGrid(11, 40);
  return Array.from({ length: 7 }, (_, row) => {
    const day = (today + row + 1) % 7; // 0 is Sunday
    return base[(day + 6) % 7].map((v, h) => (row === 6 && h > HOUR_NOW ? 0 : Math.round(v)));
  });
}
const span = (min: number) => (min < 60 ? `${min}m` : min % 60 ? `${Math.floor(min / 60)}h ${min % 60}m` : `${min / 60}h`);
const amount = (v: number, kind: "apps" | "agents") => (kind === "apps" ? span(v) : `${v} ${v === 1 ? "step" : "steps"}`);
const SHORT = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];

export function DayClose() {
  const reduce = useReduced();
  const root = useRef<HTMLElement>(null);
  const seen = useSeen(root);
  const [moved, setMoved] = useState(false);
  const [press, setPress] = useState(false);
  const [ready, setReady] = useState(false);
  const [flown, setFlown] = useState(false);
  const mine = useRef(false);
  useEffect(() => setReady(true), []);
  useEffect(() => {
    if (moved) setFlown(true);
  }, [moved]);

  // Shows the move once by itself, until the visitor does it.
  useEffect(() => {
    if (reduce || mine.current || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    setMoved(false);
    setPress(false);
    if (!seen) return;
    const a = window.setTimeout(() => setPress(true), 1500);
    const b = window.setTimeout(() => {
      setPress(false);
      setMoved(true);
    }, 1720);
    return () => {
      clearTimeout(a);
      clearTimeout(b);
    };
  }, [seen, reduce]);

  const go = (to: boolean) => {
    mine.current = true;
    setPress(false);
    setMoved(to);
  };

  return (
    <section ref={root} id="day-close" aria-labelledby="day-close-title" className="dc" data-wait={(ready && !reduce && !seen) || undefined}>
      <div aria-hidden className="dc-light" />
      <div className="dc-in">
        <div className="dc-panel panel" data-moved={moved || undefined}>
          <div aria-hidden className="grain absolute inset-0" />
          <div className="dc-body">
            <p className="dc-line">
              Good evening, <b>Alex</b>. You closed{" "}
              <b>
                <ICheck size={17} strokeWidth={1.7} /> 2 tasks
              </b>{" "}
              and focused{" "}
              <b>
                <svg viewBox="0 0 16 16" aria-hidden>
                  <path d="M8 2.2a5.8 5.8 0 1 1-4.7 2.4M8 2.2v2.2M8 8 5.2 5.2" />
                </svg>{" "}
                1 h 20 min
              </b>
              .
            </p>
            <button type="button" className="dc-move" data-press={press || undefined} disabled={moved} onClick={() => go(true)}>
              Move 2 to tomorrow
              <svg viewBox="0 0 16 16" aria-hidden>
                <path d="M3 8h10M9 4l4 4-4 4" />
              </svg>
            </button>

            <div className="dc-slots">
              <div className="dc-title" style={{ "--at": 0 } as React.CSSProperties}>
                <h3>Tasks</h3>
                <span className="dc-undo" aria-live="polite">
                  {moved && (
                    <>
                      Moved <button type="button" onClick={() => go(false)}>Undo</button>
                    </>
                  )}
                </span>
              </div>
              <h3 className="dc-title" style={{ "--at": moved ? 3 : 5 } as React.CSSProperties}>
                Tomorrow
              </h3>
              <div className="dc-row" style={{ "--at": moved ? 4 : 6 } as React.CSSProperties}>
                <span className="dc-lead"><i /></span>
                <span className="dc-name">Design review</span>
                <span className="dc-due">10:30</span>
              </div>
              <div className="dc-row" data-last aria-hidden={!moved} style={{ "--at": 7 } as React.CSSProperties}>
                <span className="dc-lead"><Ring progress={0} done={false} size={16} /></span>
                <span className="dc-name">Renew domains</span>
                <span className="dc-due">Tomorrow</span>
              </div>
              {ITEMS.map((it, i) => (
                <div
                  key={it.id}
                  className="dc-row"
                  data-done={"done" in it || undefined}
                  data-fly={it.at[0] === it.at[1] || !(moved || flown) ? undefined : moved ? "there" : "back"}
                  data-goes={it.at[0] !== it.at[1] || undefined}
                  style={{ "--at": it.at[moved ? 1 : 0], "--n": i - 2 } as React.CSSProperties}
                >
                  <span className="dc-lead"><Ring progress={"progress" in it ? it.progress : 0} done={"done" in it} size={16} /></span>
                  <span className="dc-name">{it.title}</span>
                  {!("done" in it) && <span className="dc-due" data-late={!moved || undefined}>{moved ? "Tomorrow" : "Today"}</span>}
                </div>
              ))}
            </div>
          </div>
        </div>

        <div className="dc-side">
          <h2 id="day-close-title" className="text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px] 3xl:text-[60px]">
            Done today. <span className="block text-white/55">The rest, tomorrow.</span>
          </h2>
          <Week />
        </div>
      </div>
    </section>
  );
}

function Week() {
  const now = useToday();
  const today = now ? now.getDay() : 4;
  const [kind, setKind] = useState<"apps" | "agents">("apps");
  const [at, setAt] = useState<{ d: number; h: number } | null>(null);
  const grid = useMemo(() => week(kind, today), [kind, today]);
  const max = kind === "apps" ? 60 : Math.max(...grid.flat());
  const name = (d: number) => SHORT[(today + d + 1) % 7];
  const pick = (e: React.PointerEvent<HTMLDivElement>) => {
    const box = e.currentTarget.getBoundingClientRect();
    const h = Math.floor(((e.clientX - box.left) / box.width) * 24), d = Math.floor(((e.clientY - box.top) / box.height) * 7);
    if (h < 0 || h > 23 || d < 0 || d > 6) return;
    setAt((o) => (o?.d === d && o.h === h ? o : { d, h }));
  };
  const total = grid[6].reduce((a, b) => a + b, 0);

  return (
    <div className="dc-week">
      <div className="dc-week-head">
        <h3>Activity</h3>
        <span role="group" aria-label="Show activity of">
          {(["apps", "agents"] as const).map((k) => (
            <button key={k} type="button" aria-pressed={kind === k} onClick={() => setKind(k)}>
              {k === "apps" ? "Apps" : "Agents"}
            </button>
          ))}
        </span>
      </div>
      <div className="dc-map">
        <div className="dc-days" aria-hidden>
          {grid.map((_, d) => (
            <span key={d} data-on={d === (at?.d ?? 6) || undefined}>{name(d)[0]}</span>
          ))}
        </div>
        <div
          className="dc-grid"
          tabIndex={0}
          role="group"
          aria-label="The last seven days, hour by hour. Arrow keys move."
          onPointerMove={pick}
          onPointerDown={pick}
          onPointerLeave={(e) => e.pointerType === "mouse" && setAt(null)}
          onKeyDown={(e) => {
            const by = { ArrowRight: [0, 1], ArrowLeft: [0, -1], ArrowDown: [1, 0], ArrowUp: [-1, 0] }[e.key];
            if (!by) return;
            e.preventDefault();
            setAt((o) => (o ? { d: Math.min(6, Math.max(0, o.d + by[0])), h: Math.min(23, Math.max(0, o.h + by[1])) } : { d: 6, h: 14 }));
          }}
          onBlur={() => setAt(null)}
        >
          {grid.map((row, d) =>
            row.map((v, h) => (
              <i
                key={`${d}-${h}`}
                data-on={(at?.d === d && at.h === h) || undefined}
                style={{ "--v": v === 0 ? 0 : LEVEL[Math.min(4, Math.max(1, Math.ceil((v / max) * 4)))], "--w": d + h } as React.CSSProperties}
              />
            )),
          )}
        </div>
        <div className="dc-hours" aria-hidden>
          <span>00</span>
          <span>06</span>
          <span>12</span>
          <span>18</span>
        </div>
      </div>
      <p className="dc-read" aria-live="polite">
        {at ? (
          <>
            {name(at.d)} {String(at.h).padStart(2, "0")}:00 <b>{amount(grid[at.d][at.h], kind)}</b>
          </>
        ) : (
          <>
            <b>{amount(total, kind)}</b> today
          </>
        )}
      </p>
    </div>
  );
}
