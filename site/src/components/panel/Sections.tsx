"use client";

import { useMemo, useState } from "react";
import { demoAccounts, demoAgenda, providerColor, providerName, weekGrid } from "@/lib/demo";
import { usePanel } from "./state";
import { IBell, ICalendar, ICheck, IVideo, ProviderMark } from "./icons";

export function Summary() {
  const { state, greeting, today } = usePanel();
  const open = state.tasks.filter((t) => !t.done && !t.waitIn).length;
  const meetings = demoAgenda.filter((a) => a.kind === "event").length;
  const day = today ? today.toLocaleDateString("en-US", { weekday: "long" }) : "Thursday";
  const date = today ? today.toLocaleDateString("en-US", { month: "short", day: "numeric" }) : "Dec 31";
  return (
    <div>
      <p className="text-[12px] font-medium tracking-[-0.005em]">
        <span className="text-white">{day}</span> <span className="text-faint">{date}</span>
      </p>
      <p className="mt-2.5 text-[20px] leading-[1.3] font-semibold tracking-[-0.025em] text-white/50">
        {greeting}, <span className="text-white">Alex.</span> You have{" "}
        <span className="whitespace-nowrap text-white">
          <ICalendar size={17} className="mb-[3px] inline" /> {meetings} meetings
        </span>{" "}
        and{" "}
        <span className="whitespace-nowrap text-white">
          <ICheck size={17} className="mb-[3px] inline" /> {open} {open === 1 ? "task" : "tasks"}
        </span>{" "}
        today.
      </p>
    </div>
  );
}

export function Today() {
  return (
    <ul className="-mx-2">
      {demoAgenda.map((a) => (
        <li key={a.id} className="flex items-center gap-2.5 rounded-[10px] px-2 py-[6px] hover:bg-white/[.045]">
          <span className="h-7 w-[3px] shrink-0 rounded-full" style={{ background: a.color }} aria-hidden />
          <div className="min-w-0 flex-1">
            <p className="truncate text-[13px] leading-5 text-white">{a.title}</p>
            <p className="text-[11.5px] leading-4 text-white/55 tabular-nums">
              {a.kind === "reminder" ? (
                <>
                  <IBell size={11} className="mb-[2px] inline" /> Reminder, due today
                </>
              ) : (
                `${a.time} to ${a.end}`
              )}
            </p>
          </div>
          {a.join && (
            <a
              href="#join"
              onClick={(e) => e.preventDefault()}
              aria-label={`Join ${a.title} on ${a.join}`}
              className="flex items-center gap-1 rounded-full bg-white px-2.5 py-[3px] text-[11.5px] font-semibold text-black/85 hover:bg-white/90"
            >
              <IVideo size={12} /> Join
            </a>
          )}
        </li>
      ))}
    </ul>
  );
}

export function TickBar({ left, color, ticks = 28 }: { left: number; color: string; ticks?: number }) {
  const on = Math.round(left * ticks);
  return (
    <div className="flex h-[18px] items-stretch gap-[2px]" role="img" aria-label={`${Math.round(left * 100)} percent left`}>
      {Array.from({ length: ticks }, (_, i) => (
        <span key={i} className="w-[2.5px] rounded-full" style={{ background: i < on ? `linear-gradient(${color}, color-mix(in srgb, ${color} 62%, transparent))` : "rgba(255,255,255,.09)" }} />
      ))}
    </div>
  );
}

export function Accounts() {
  return (
    <ul className="space-y-1">
      {demoAccounts.map((a) => (
        <li key={a.id} className="flex items-center gap-2.5 py-[5px]">
          <span className="grid size-7 shrink-0 place-items-center rounded-[8px] bg-white/[.07]">
            <ProviderMark provider={a.provider} size={16} />
          </span>
          <div className="min-w-0 flex-1">
            <p className="truncate text-[12.5px] leading-[17px] text-white">{a.provider === "antigravity" ? providerName[a.provider] : a.name}</p>
            <p className="truncate text-[11px] leading-[15px] text-white/55">
              {providerName[a.provider]} · {a.plan}
            </p>
          </div>
          <div className="flex flex-col items-end gap-[3px]">
            <TickBar left={a.left} color={providerColor[a.provider]} />
            <p className="text-[10.5px] leading-[13px] text-white/55 tabular-nums">
              <span className="text-white">{Math.round(a.left * 100)}%</span> · resets {a.resets}
            </p>
          </div>
        </li>
      ))}
    </ul>
  );
}

const DAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

export function Activity() {
  const [view, setView] = useState<"apps" | "agents">("apps");
  const [hover, setHover] = useState<{ d: number; h: number } | null>(null);
  const grid = useMemo(() => (view === "apps" ? weekGrid(4, 60) : weekGrid(11, 40)), [view]);
  const max = useMemo(() => Math.max(...grid.flat()), [grid]);
  const cell = hover ? grid[hover.d][hover.h] : 0;
  const detail = hover
    ? `${DAYS[hover.d]} ${String(hover.h).padStart(2, "0")}:00 · ${cell === 0 ? "nothing" : view === "apps" ? `${Math.round(cell)} min in front` : `${Math.round(cell)} agent steps`}`
    : view === "apps"
      ? "Time in front, per hour. Stays on this Mac."
      : "Claude Code and Codex steps, per hour.";

  return (
    <div>
      <div role="tablist" aria-label="Activity view" className="mb-2.5 inline-flex rounded-full bg-white/[.06] p-[2px] text-[11px]">
        {(["apps", "agents"] as const).map((v) => (
          <button
            key={v}
            role="tab"
            type="button"
            aria-selected={view === v}
            onClick={() => setView(v)}
            className={`rounded-full px-2.5 py-[3px] font-medium transition-colors ${view === v ? "bg-white/[.12] text-white" : "text-white/55 hover:text-white"}`}
          >
            {v === "apps" ? "Apps" : "Agents"}
          </button>
        ))}
      </div>
      <div className="grid gap-[2.5px]" style={{ gridTemplateColumns: "22px repeat(24, minmax(0, 1fr))" }} onMouseLeave={() => setHover(null)}>
        {grid.map((row, d) => (
          <div key={d} className="contents">
            <span className="text-[9.5px] leading-none text-faint self-center">{DAYS[d][0]}</span>
            {row.map((v, h) => {
              const t = v / max;
              const active = hover?.d === d && hover?.h === h;
              return (
                <span
                  key={h}
                  onMouseEnter={() => setHover({ d, h })}
                  className="aspect-square rounded-[2.5px] transition-transform duration-150"
                  style={{
                    background: v === 0 ? "rgba(255,255,255,.055)" : `rgba(240,80,155,${0.18 + t * 0.82})`,
                    transform: active ? "scale(1.35)" : undefined,
                    boxShadow: active ? "0 0 0 1px rgba(255,255,255,.7)" : t > 0.75 ? "0 0 8px rgba(240,80,155,.35)" : undefined,
                  }}
                />
              );
            })}
          </div>
        ))}
      </div>
      <p className="mt-2 text-[11px] text-white/55 tabular-nums" aria-live="polite">
        {detail}
      </p>
    </div>
  );
}
