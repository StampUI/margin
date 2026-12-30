"use client";

import { useRef, useState } from "react";
import { useMotionValueEvent, useScroll } from "motion/react";
import { Panel, type SectionKey } from "./panel/Panel";
import { PanelProvider } from "./panel/state";
import { Tasks } from "./panel/Tasks";
import { Accounts, Activity, Today } from "./panel/Sections";
import { Composer } from "./panel/Composer";

type Item = { key: SectionKey; title: string; body: string; tint: string };

const ITEMS: Item[] = [
  {
    key: "tasks",
    title: "Tasks",
    body: "A big task stays one line. Its steps open with the chevron, and the ring fills green as they get done. Type one line and get a task with steps and a due date.",
    tint: "radial-gradient(90% 80% at 75% 20%, #2c5f93 0%, #14304f 45%, #070a10 100%)",
  },
  {
    key: "today",
    title: "Today",
    body: "Events from Apple Calendar and reminders that are due. Join Zoom, Meet, Teams or Webex calls in one click. When today is over, you see tomorrow.",
    tint: "radial-gradient(90% 80% at 75% 20%, #5a4a9a 0%, #2a2350 45%, #08080f 100%)",
  },
  {
    key: "accounts",
    title: "AI accounts",
    body: "Every signed in Claude Code account, plus Codex and Antigravity, found on their own. Quota left and when it resets. Margin asks each vendor's CLI and never reads a token.",
    tint: "radial-gradient(90% 80% at 75% 20%, #9a5634 0%, #4a2618 45%, #0c0807 100%)",
  },
  {
    key: "activity",
    title: "Activity",
    body: "Seven days by twenty four hours. Apps shows your time in front of each app and stays on this Mac. Agents shows Claude Code and Codex steps per hour.",
    tint: "radial-gradient(90% 80% at 75% 20%, #8e2f63 0%, #43172f 45%, #0c0609 100%)",
  },
  {
    key: "agent",
    title: "Agent",
    body: "Pick a folder, an account and Read, Edit or Full access, then give it a small job. You see live status, then the answer. Auto uses the account with the most quota left.",
    tint: "radial-gradient(90% 80% at 75% 20%, #1b2b52 0%, #0b1226 45%, #050608 100%)",
  },
];

function Heading() {
  return (
    <div>
      <p className="text-[12.5px] font-medium tracking-[0.02em] text-white/70">The panel</p>
      <h2 className="mt-3 text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] text-balance sm:text-[46px]">
        Five things you check all day. <span className="text-white/55">One click away.</span>
      </h2>
    </div>
  );
}

export function Story() {
  return (
    <section id="tour" aria-label="Tour of the panel" className="relative scroll-mt-[var(--menubar-h)]">
      <div className="hidden lg:motion-safe:block">
        <Pinned />
      </div>
      <div className="lg:motion-safe:hidden">
        <Stacked />
      </div>
    </section>
  );
}

function Pinned() {
  const ref = useRef<HTMLDivElement>(null);
  const [active, setActive] = useState(0);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end end"] });
  useMotionValueEvent(scrollYProgress, "change", (p) => {
    const i = Math.min(ITEMS.length - 1, Math.max(0, Math.floor(p * ITEMS.length * 0.999)));
    setActive((a) => (a === i ? a : i));
  });

  const jump = (i: number) => {
    const el = ref.current;
    if (!el) return;
    const top = el.getBoundingClientRect().top + window.scrollY;
    const span = el.offsetHeight - window.innerHeight;
    window.scrollTo({ top: top + span * ((i + 0.5) / ITEMS.length), behavior: "smooth" });
  };

  return (
    <div ref={ref} style={{ height: `${ITEMS.length * 85 + 15}vh` }} className="relative">
      <div className="sticky top-[var(--menubar-h)] h-[calc(100vh-var(--menubar-h))] overflow-hidden">
        {/* atmosphere: one layer per stage, crossfaded */}
        {ITEMS.map((it, i) => (
          <div
            key={it.key}
            aria-hidden
            className="absolute inset-0 transition-opacity duration-[1200ms] ease-out"
            style={{ background: it.tint, opacity: active === i ? 1 : 0 }}
          />
        ))}
        <div aria-hidden className="grain absolute inset-0" />
        <div aria-hidden className="absolute inset-x-0 top-0 h-40 bg-gradient-to-b from-ink to-transparent" />
        <div aria-hidden className="absolute inset-x-0 bottom-0 h-40 bg-gradient-to-t from-ink to-transparent" />

        <div className="relative mx-auto grid h-full max-w-[1240px] grid-cols-[minmax(0,1fr)_minmax(0,1.05fr)] items-center gap-16 px-10">
          <div>
            <Heading />
            <ol className="mt-12 border-t border-white/10">
              {ITEMS.map((it, i) => {
                const on = i === active;
                return (
                  <li key={it.key} className="border-b border-white/10">
                    <button
                      type="button"
                      onClick={() => jump(i)}
                      aria-current={on ? "step" : undefined}
                      className="flex w-full items-baseline gap-4 py-4 text-left transition-opacity duration-500"
                      style={{ opacity: on ? 1 : 0.5 }}
                    >
                      <span className="w-6 font-mono text-[12px] text-white/70 tabular-nums">0{i + 1}</span>
                      <span className="flex-1">
                        <span className="block text-[19px] font-medium tracking-[-0.01em] text-white">{it.title}</span>
                        <span
                          className="grid transition-[grid-template-rows,opacity] duration-500"
                          style={{ gridTemplateRows: on ? "1fr" : "0fr", opacity: on ? 1 : 0 }}
                        >
                          <span className="overflow-hidden">
                            <span className="block max-w-[440px] pt-2 text-[15px] leading-[1.55] text-white/75">{it.body}</span>
                          </span>
                        </span>
                      </span>
                    </button>
                  </li>
                );
              })}
            </ol>
          </div>

          {/* a small desktop: menu bar strip, and the panel on the right edge */}
          <div className="relative h-[min(720px,calc(100vh-var(--menubar-h)-80px))] overflow-hidden rounded-[26px] border border-white/10 shadow-[0_40px_120px_-30px_rgba(0,0,0,.8)]">
            {ITEMS.map((it, i) => (
              <div
                key={it.key}
                aria-hidden
                className="absolute inset-0 transition-opacity duration-[1200ms]"
                style={{ background: it.tint.replace("at 75% 20%", "at 30% 10%"), opacity: active === i ? 1 : 0 }}
              />
            ))}
            <div aria-hidden className="grain absolute inset-0" />
            <div aria-hidden className="relative flex h-[26px] items-center justify-between border-b border-white/[.06] bg-black/20 px-4 text-[11.5px] font-medium text-white/85 backdrop-blur-md">
              <span className="font-semibold">Margin</span>
              <span className="rounded-[4px] bg-white/20 px-1.5 tabular-nums">Thu Dec 31&nbsp;&nbsp;9:41 AM</span>
            </div>
            <p aria-hidden className="absolute top-[52px] left-7 text-[30px] leading-[1.1] font-semibold tracking-[-0.025em]">
              <span className="block text-white">Thursday</span>
              <span className="block text-white/45">Dec 31</span>
            </p>
            <div className="absolute top-[26px] right-0 bottom-0 w-[360px]">
              <PanelProvider>
                <Panel focus={ITEMS[active].key} autoplay={ITEMS[active].key === "agent"} className="h-full" />
              </PanelProvider>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

function Part({ k }: { k: SectionKey }) {
  if (k === "tasks") return <Tasks />;
  if (k === "today") return <Today />;
  if (k === "accounts") return <Accounts />;
  if (k === "activity") return <Activity />;
  return <Composer />;
}

function Stacked() {
  return (
    <div className="mx-auto max-w-[640px] px-5 py-24 sm:py-32">
      <Heading />
      <PanelProvider>
        <ol className="mt-14 space-y-16">
          {ITEMS.map((it, i) => (
            <li key={it.key}>
              <p className="font-mono text-[12px] text-white/70">0{i + 1}</p>
              <h3 className="mt-1 text-[22px] font-medium tracking-[-0.015em]">{it.title}</h3>
              <p className="mt-2 text-[15.5px] leading-[1.55] text-white/75">{it.body}</p>
              <div className="relative mt-6 overflow-hidden rounded-[24px] p-3 sm:p-6" style={{ background: it.tint }}>
                <div aria-hidden className="grain absolute inset-0" />
                <div className="relative rounded-[18px] bg-[rgba(10,13,19,.6)] px-4 py-3.5">
                  <Part k={it.key} />
                </div>
              </div>
            </li>
          ))}
        </ol>
      </PanelProvider>
    </div>
  );
}
