"use client";

import { useEffect, useRef, useState } from "react";
import { providerColor, providerName } from "@/lib/demo";
import { useReduced } from "@/lib/useReduced";
import { ProviderMark } from "./panel/icons";
import { useSeen } from "./QuickAdd";
import "./sections-new.css";

/**
 * The app's AI accounts, at the width of the page. Each row is what AccountsView.swift draws: the tighter limit as
 * 28 ticks, a brighter tick where an even pace would be, and when it ends early, the time.
 */

type Limit = { label: string; left: number; resets: string; pace: number };
type Row = { id: string; provider: keyof typeof providerColor; name: string; plan: string; detail: string; early?: boolean; tight: 0 | 1; limits: [Limit, Limit] };

// pace is the share of the window that has passed: 1 - time to reset / 5 hours or a week.
const ROWS: Row[] = [
  { id: "a", provider: "claude", name: "alex@northwind.co", plan: "Max 20x", detail: "5h resets in 3h 24m", tight: 0, limits: [{ label: "5h", left: 0.88, resets: "3h 24m", pace: 0.32 }, { label: "Week", left: 0.92, resets: "5d 3h", pace: 0.27 }] },
  { id: "b", provider: "codex", name: "alex@northwind.co", plan: "Plus", detail: "Week resets in 3d 2h", tight: 1, limits: [{ label: "5h", left: 0.93, resets: "1h 10m", pace: 0.77 }, { label: "Week", left: 0.76, resets: "3d 2h", pace: 0.56 }] },
  { id: "c", provider: "antigravity", name: "Antigravity", plan: "Pro", detail: "5h resets in 42m", tight: 0, limits: [{ label: "5h", left: 0.54, resets: "42m", pace: 0.86 }, { label: "Week", left: 0.82, resets: "4d", pace: 0.43 }] },
  { id: "d", provider: "claude", name: "studio@halo.dev", plan: "Team", detail: "Runs out around 20:00", early: true, tight: 0, limits: [{ label: "5h", left: 0.39, resets: "3h 24m", pace: 0.32 }, { label: "Week", left: 0.7, resets: "2d 23h", pace: 0.57 }] },
];
const COUNT = 28;

function Bar({ limit, small }: { limit: Limit; small?: boolean }) {
  const lit = Math.max(1, Math.round(limit.left * COUNT));
  const mark = Math.min(COUNT - 1, Math.max(0, Math.round((1 - limit.pace) * COUNT) - 1));
  return (
    <span className="qu-bar" data-small={small || undefined} aria-hidden>
      {Array.from({ length: COUNT }, (_, i) => (
        <i key={i} data-lit={i < lit || undefined} data-pace={i === mark || undefined} style={{ "--i": i } as React.CSSProperties} />
      ))}
    </span>
  );
}

export function Quota() {
  const reduce = useReduced();
  const root = useRef<HTMLElement>(null);
  const seen = useSeen(root);
  const [ready, setReady] = useState(false);
  const [open, setOpen] = useState<string | null>(null);
  const [round, setRound] = useState(0);
  const [spin, setSpin] = useState(false);

  // Without JavaScript the bars are simply full. With it they wait, empty, until they are seen.
  useEffect(() => setReady(true), []);
  const empty = (ready && !reduce && !seen) || spin;

  const refresh = () => {
    if (spin) return;
    setRound((n) => n + 1);
    setSpin(true);
    window.setTimeout(() => setSpin(false), 240);
  };

  return (
    <section ref={root} id="quota" aria-labelledby="quota-title" className="qu">
      <div aria-hidden className="qu-light" />
      <div className="qu-in">
        <div className="qu-words">
          <h2 id="quota-title" className="text-balance text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px] 3xl:text-[60px]">
            Know before <span className="text-white/55">you run out.</span>
          </h2>
          <p className="max-w-[350px] text-[16px] leading-[1.6] text-white/70">Fall behind the bright tick, and the row says when it runs out.</p>
        </div>

        <div className="qu-panel panel" data-empty={empty || undefined}>
          <div aria-hidden className="grain absolute inset-0" />
          <div className="qu-head">
            <h3>AI accounts</h3>
            <button type="button" onClick={refresh} aria-label="Refresh">
              <svg viewBox="0 0 16 16" aria-hidden style={{ transform: `rotate(${round * 360}deg)` }}>
                <path d="M13 8a5 5 0 1 1-1.6-3.7M11.8 1.9v2.7H9.1" />
              </svg>
            </button>
          </div>
          <ul onPointerLeave={(e) => e.pointerType === "mouse" && setOpen(null)}>
            {ROWS.map((r, n) => {
              const on = open === r.id;
              const main = r.limits[r.tight];
              return (
                <li key={r.id} data-early={r.early || undefined} data-open={on || undefined} style={{ "--tint": providerColor[r.provider], "--n": n } as React.CSSProperties}>
                  <button
                    type="button"
                    aria-expanded={on}
                    aria-label={`${providerName[r.provider]}, ${r.name}, ${Math.round(main.left * 100)} percent left. ${r.detail}. ${r.limits.map((l) => `${l.label}: ${Math.round(l.left * 100)} percent, resets in ${l.resets}`).join(". ")}`}
                    onPointerEnter={(e) => e.pointerType === "mouse" && setOpen(r.id)}
                    onClick={(e) => (e.nativeEvent as PointerEvent).pointerType !== "mouse" && setOpen(on ? null : r.id)}
                    onFocus={(e) => e.currentTarget.matches(":focus-visible") && setOpen(r.id)}
                    onBlur={() => setOpen((o) => (o === r.id ? null : o))}
                  >
                    <span className="qu-icon"><ProviderMark provider={r.provider} size={20} /></span>
                    <span className="qu-who">
                      <b>{r.name}</b>
                      <small>{r.detail}</small>
                      <small className="qu-plan">{r.provider === "antigravity" ? r.plan : `${providerName[r.provider]} ${r.plan}`}</small>
                    </span>
                    <span className="qu-main">
                      <Bar limit={main} />
                      <em>{Math.round(main.left * 100)}%</em>
                    </span>
                    <span className="qu-limits" aria-hidden>
                      {r.limits.map((l) => (
                        <span key={l.label}>
                          <b>{l.label}</b>
                          <Bar limit={l} small />
                          <small>resets in {l.resets}</small>
                          <em>{Math.round(l.left * 100)}%</em>
                        </span>
                      ))}
                    </span>
                  </button>
                </li>
              );
            })}
          </ul>
        </div>
      </div>
    </section>
  );
}
