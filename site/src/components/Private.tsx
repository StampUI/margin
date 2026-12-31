"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { demoAccounts, demoAgenda, providerColor, providerName } from "@/lib/demo";
import { useReduced } from "@/lib/useReduced";
import { IBell, IHome, IVideo, ProviderMark } from "./panel/icons";
import { TickBar } from "./panel/Sections";
import { useToday } from "./panel/state";
import { Ring } from "./panel/Tasks";

/**
 * A call beside the panel. The rules are the app's own (Privacy.swift): a call blurs everything until it ends, the eye at the
 * top and Cmd+B blur or show everything, the eye on a section blurs that section, a right-click blurs one row, and a click on
 * something blurred shows it.
 */

type P = React.SVGProps<SVGSVGElement> & { size?: number };
const Glyph = ({ size = 16, children, ...p }: P) => (
  <svg width={size} height={size} viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round" aria-hidden {...p}>
    {children}
  </svg>
);
const IEye = ({ off, ...p }: P & { off?: boolean }) => (
  <Glyph {...p}>
    <path d="M1.6 8s2.3-4.4 6.4-4.4S14.4 8 14.4 8s-2.3 4.4-6.4 4.4S1.6 8 1.6 8z" />
    <circle cx="8" cy="8" r="1.9" />
    {off && <path d="M2.6 2.6l10.8 10.8" />}
  </Glyph>
);
const IMic = (p: P) => (
  <Glyph {...p}>
    <rect x="5.6" y="1.6" width="4.8" height="8" rx="2.4" />
    <path d="M3.4 7.6a4.6 4.6 0 0 0 9.2 0M8 12.2v2.2" />
  </Glyph>
);
const IScreen = (p: P) => (
  <Glyph {...p}>
    <rect x="1.8" y="2.8" width="12.4" height="8.4" rx="1.6" />
    <path d="M5.6 13.6h4.8" />
  </Glyph>
);

const FACTS = [
  { icon: IHome, text: "Everything stays on your Mac." },
  { icon: IMic, text: "On a call, it blurs by itself." },
  { icon: IEye, text: "Blur all, a section or one row." },
];

type SectionId = "today" | "tasks" | "accounts";
const TITLES: Record<SectionId, string> = { today: "Today", tasks: "Tasks", accounts: "AI accounts" };

const Text = ({ title, sub }: { title: string; sub?: React.ReactNode }) => (
  <span className="min-w-0 flex-1">
    <span className="block truncate text-[13px] leading-5 text-white">{title}</span>
    {sub && <span className="block truncate text-[11.5px] leading-4 text-white/55 tabular-nums">{sub}</span>}
  </span>
);
const Task = ({ title, progress = 0, children }: { title: string; progress?: number; children?: React.ReactNode }) => (
  <>
    <Ring progress={progress} done={false} />
    <Text title={title} />
    {children}
  </>
);

const TASKS = [
  { id: "t1", name: "Northwind website", node: <Task title="Northwind website" progress={1 / 3}><span className="text-[11.5px] text-[#F0A283]">Today</span></Task> },
  { id: "t2", name: "Logo for Halo", node: <Task title="Logo for Halo"><span className="rounded-[5px] bg-[#D97757]/15 px-1.5 py-px font-mono text-[10.5px] font-medium text-[#F0A283]">12d</span></Task> },
  { id: "t4", name: "Renew domains", node: <Task title="Renew domains"><span className="text-[11.5px] text-dim">Tomorrow</span></Task> },
];

export function Private() {
  const reduce = useReduced();
  const today = useToday();
  const stage = useRef<HTMLDivElement>(null);
  const [manual, setManual] = useState(false);
  const [call, setCall] = useState(false);
  /** The microphone is heard a moment after the call starts, as on a Mac. */
  const [heard, setHeard] = useState(false);
  const [shown, setShown] = useState(false);
  const [marked, setMarked] = useState<string[]>([]);
  const [peeked, setPeeked] = useState<string[]>([]);
  const [seconds, setSeconds] = useState(0);
  const mine = useRef(false);

  const all = manual || (heard && !shown);

  const toggleAll = useCallback(() => {
    mine.current = true;
    if (all) {
      setManual(false);
      setShown(heard);
    } else setManual(true);
    setPeeked([]);
  }, [all, heard]);

  const mark = (key: string) => {
    mine.current = true;
    setPeeked([]);
    setMarked((m) => (m.includes(key) ? m.filter((x) => x !== key) : [...m, key]));
  };
  const setCalling = (on: boolean) => {
    mine.current = true;
    setCall(on);
  };

  // The call starts by itself once, when the scene is first seen.
  useEffect(() => {
    const el = stage.current;
    if (!el) return;
    if (reduce) {
      setCall(true);
      return;
    }
    let id = 0;
    const io = new IntersectionObserver(([e]) => {
      clearTimeout(id);
      if (!e.isIntersecting) return;
      id = window.setTimeout(() => {
        io.disconnect();
        if (!mine.current) setCall(true);
      }, 1000);
    }, { threshold: 0.6 });
    io.observe(el);
    return () => {
      clearTimeout(id);
      io.disconnect();
    };
  }, [reduce]);

  useEffect(() => {
    if (!call) {
      setHeard(false);
      setShown(false);
      setPeeked([]);
      setSeconds(0);
      return;
    }
    const mic = window.setTimeout(() => {
      setHeard(true);
      setPeeked([]);
    }, reduce ? 0 : 450);
    const id = reduce ? 0 : window.setInterval(() => setSeconds((s) => s + 1), 1000);
    return () => {
      clearTimeout(mic);
      clearInterval(id);
    };
  }, [call, reduce]);

  // Cmd+B, while the scene is on screen and nobody is typing.
  const flip = useRef(toggleAll);
  flip.current = toggleAll;
  useEffect(() => {
    const el = stage.current;
    if (!el) return;
    let seen = false;
    const io = new IntersectionObserver(([e]) => (seen = e.intersectionRatio >= 0.4), { threshold: [0, 0.4, 0.8] });
    io.observe(el);
    const key = (e: KeyboardEvent) => {
      if (!seen || e.code !== "KeyB" || !(e.metaKey || e.ctrlKey) || e.shiftKey || e.altKey) return;
      if (/^(INPUT|TEXTAREA|SELECT)$/.test((e.target as HTMLElement).tagName)) return;
      e.preventDefault();
      if (!e.repeat) flip.current();
    };
    window.addEventListener("keydown", key);
    return () => {
      io.disconnect();
      window.removeEventListener("keydown", key);
    };
  }, []);

  const row = (section: SectionId, id: string, name: string, node: React.ReactNode) => {
    const hidden = !peeked.includes(id) && (all || marked.includes(section) || marked.includes(id));
    return (
      <li key={id} className="veil" data-hidden={hidden} title={hidden ? "Click to show" : "Right-click to blur"} onContextMenu={(e) => { e.preventDefault(); mark(id); }}>
        <div aria-hidden={hidden} inert={hidden}>{node}</div>
        {hidden && <button type="button" aria-label={`Hidden. Show ${name}`} onClick={() => { mine.current = true; setPeeked((p) => [...p, id]); }} />}
      </li>
    );
  };

  const section = (id: SectionId, rows: React.ReactNode) => {
    const on = marked.includes(id);
    return (
      <div className="private-part">
        <div className="flex h-6 items-center justify-between px-2">
          <h3 className="text-[11.5px] font-medium text-white/65">{TITLES[id]}</h3>
          <Eye on={on} size={13} label={`${on ? "Show" : "Blur"} ${TITLES[id]}`} onClick={() => mark(id)} />
        </div>
        <ul>{rows}</ul>
      </div>
    );
  };

  return (
    <section id="private" aria-labelledby="private-title" className="relative flex min-h-svh scroll-mt-0 items-center overflow-hidden bg-ink pt-[calc(var(--menubar-h)+20px)] pb-8">
      <div className="private">
        <div className="private-words">
          <h2 id="private-title" className="text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px] 3xl:text-[60px]">
            Private <span className="text-white/55 lg:block">by design.</span>
          </h2>
          <ul>
            {FACTS.map((f) => (
              <li key={f.text}>
                <f.icon size={18} className="mt-[3px] shrink-0 text-[#9cc4ff]" />
                {f.text}
              </li>
            ))}
          </ul>
        </div>

        <div ref={stage} role="group" aria-label="A call beside the panel, with sample data" className="private-stage" data-call={call}>
          <div aria-hidden className="private-light" />
          <div className="private-call win">
            <div className="win-bar">
              <span className="win-lights" aria-hidden><i /><i /><i /></span>
              <span className="win-title">Call with Halo</span>
              <span className="private-time" aria-live="polite">{call ? `On a call ${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}` : "Not started"}</span>
            </div>
            <div className="private-people" aria-hidden>
              <div className="private-face"><span>H</span><b>Halo</b></div>
              <div className="private-face" data-who="you"><span>A</span><b>{call ? "Alex, sharing the screen" : "Alex"}</b></div>
            </div>
            <div className="private-bar">
              <span className="private-tool" data-on={call} aria-hidden><IMic size={17} /></span>
              <span className="private-tool" data-on={call} aria-hidden><IVideo size={17} /></span>
              <span className="private-tool" data-on={call} aria-hidden><IScreen size={17} /></span>
              <button type="button" onClick={() => setCalling(!call)} data-on={call}>{call ? "Leave" : "Join"}</button>
            </div>
          </div>

          <div className="private-panel panel">
            <div aria-hidden className="grain absolute inset-0" />
            <div className="relative">
              <div className="flex items-center justify-between px-2 pb-1.5">
                <p className="text-[12px] font-medium">
                  <span className="text-white">{today ? today.toLocaleDateString("en-US", { weekday: "long" }) : "Thursday"}</span>{" "}
                  <span className="text-faint">{today ? today.toLocaleDateString("en-US", { month: "short", day: "numeric" }) : "Dec 31"}</span>
                </p>
                <Eye on={all} size={16} keys label={all ? (heard && !manual ? "Blurred during your call. Show all" : "Show all") : "Blur everything"} onClick={toggleAll} />
              </div>
              {section("today", demoAgenda.map((a) => row("today", a.id, a.title, (
                <>
                  <span className="h-7 w-[3px] shrink-0 rounded-full" style={{ background: a.color }} />
                  <Text title={a.title} sub={a.end ? `${a.time} to ${a.end}` : <><IBell size={11} className="mb-[2px] inline" /> Reminder, due today</>} />
                  {a.join && (
                    <button type="button" onClick={() => setCalling(true)} aria-label={`Join ${a.title}`} className="flex items-center gap-1 rounded-full bg-white px-2.5 py-[3px] text-[11.5px] font-semibold text-black/85 hover:bg-white/90">
                      <IVideo size={12} /> Join
                    </button>
                  )}
                </>
              ))))}
              {section("tasks", TASKS.map((t) => row("tasks", t.id, t.name, t.node)))}
              {section("accounts", demoAccounts.slice(0, 2).map((a) => row("accounts", a.id, a.name, (
                <>
                  <span className="grid size-7 shrink-0 place-items-center rounded-[8px] bg-white/[.07]"><ProviderMark provider={a.provider} size={16} /></span>
                  <Text title={a.name} sub={`${providerName[a.provider]} · ${a.plan}`} />
                  <span className="flex flex-col items-end gap-[3px]">
                    <TickBar left={a.left} color={providerColor[a.provider]} ticks={20} />
                    <span className="text-[10.5px] leading-[13px] text-white/55 tabular-nums"><span className="text-white">{Math.round(a.left * 100)}%</span> · resets {a.resets}</span>
                  </span>
                </>
              ))))}
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}

const Eye = ({ on, label, size, keys, onClick }: { on: boolean; label: string; size: number; keys?: boolean; onClick: () => void }) => (
  <button type="button" onClick={onClick} aria-pressed={on} aria-label={label} title={label} className={`flex h-6 items-center gap-1.5 rounded-full px-1.5 hover:bg-white/10 hover:text-white ${on ? "text-white" : "text-white/50"}`}>
    {keys && <span aria-hidden className="text-[11px] font-medium text-white/50 [@media(hover:none)]:hidden">⌘B</span>}
    <IEye size={size} off={on} />
  </button>
);
