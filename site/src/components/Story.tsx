"use client";

import { useRef, useState } from "react";
import { motion, useMotionValueEvent, useScroll, useTransform } from "motion/react";
import { useSceneLight } from "@/lib/sceneLight";
import { Panel, type SectionKey } from "./panel/Panel";
import { PanelProvider } from "./panel/state";
import { Tasks } from "./panel/Tasks";
import { Accounts, Activity, Today } from "./panel/Sections";
import { Composer } from "./panel/Composer";
import { useDesktop } from "./Desktop";
import { useReduced } from "@/lib/useReduced";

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
      <h2 className="mt-3 text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] text-balance sm:text-[46px] 3xl:text-[60px]">
        Five things you check all day. <span className="text-white/55">One click away.</span>
      </h2>
    </div>
  );
}

export function Story() {
  const reduce = useReduced();
  const { wide } = useDesktop();
  return (
    <section id="tour" aria-label="Tour of the panel" className="relative scroll-mt-[var(--menubar-h)]">
      {/* Not mounted at all with reduced motion, so its scroll-linked light leaves nothing running. */}
      {!reduce && wide && (
        <div className="hidden lg:motion-safe:block">
          <PanelProvider>
            <Pinned />
          </PanelProvider>
        </div>
      )}
      <div className="lg:motion-safe:hidden">
        <Stacked />
      </div>
    </section>
  );
}

function Pinned() {
  const ref = useRef<HTMLDivElement>(null);
  const { open } = useDesktop();
  const [active, setActive] = useState(0);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end end"] });
  const { scrollYProgress: around } = useScroll({ target: ref, offset: ["start end", "end start"] });
  const light = useSceneLight(ref, around);
  // While the scene comes in or leaves, its light also melts at the top and bottom, so no line shows where the sections meet.
  const mask = useTransform(light, (v) => {
    if (v > 0.995) return "none";
    const f = (50 * Math.sqrt(1 - v)).toFixed(1);
    return `linear-gradient(180deg, transparent, #000 ${f}%, #000 calc(100% - ${f}%), transparent)`;
  });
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
        {/* atmosphere: one layer per stage, crossfaded; it rises out of the dark as the section arrives and sinks as it leaves */}
        <motion.div aria-hidden className="absolute inset-0" style={{ opacity: light, maskImage: mask, WebkitMaskImage: mask }}>
          {ITEMS.map((it, i) => (
            <div
              key={it.key}
              className="absolute inset-0 transition-opacity duration-[1200ms] ease-out"
              style={{ background: it.tint, opacity: active === i ? 1 : 0 }}
            />
          ))}
          <div className="grain absolute inset-0" />
        </motion.div>
        {/* extra light where the panel hangs, like the top right of a desktop */}
        <motion.div aria-hidden className="absolute inset-y-0 right-0 w-[60%]" style={{ opacity: light, maskImage: mask, WebkitMaskImage: mask, background: "radial-gradient(70% 60% at 100% 0%, rgba(150,190,240,.14), transparent 70%)" }} />

        <div className="relative h-full">
          <div
            className="absolute inset-y-0 left-0 flex items-center justify-center px-10"
            style={{ right: "calc(380px + clamp(40px, 6vw, 160px))" }}
          >
            <div className="w-full max-w-[clamp(540px,38vw,760px)]">
              <Heading />
              <ol className="mt-12 border-t border-white/10">
                {ITEMS.map((it, i) => {
                  const on = i === active;
                  return (
                    <li key={it.key} className="border-b border-white/10 transition-opacity duration-500" style={{ opacity: on ? 1 : 0.5 }}>
                      <button
                        type="button"
                        onClick={() => jump(i)}
                        aria-current={on ? "step" : undefined}
                        className="flex w-full items-baseline gap-4 py-4 text-left"
                      >
                        <span className="w-6 font-mono text-[12px] text-white/70 tabular-nums">0{i + 1}</span>
                        <span className="flex-1 text-[19px] font-medium tracking-[-0.01em] text-white 3xl:text-[22px]">{it.title}</span>
                      </button>
                      <div
                        className="grid pl-10 transition-[grid-template-rows,opacity] duration-500"
                        style={{ gridTemplateRows: on ? "1fr" : "0fr", opacity: on ? 1 : 0 }}
                        aria-hidden={!on}
                      >
                        <div className="overflow-hidden">
                          <p className="max-w-[560px] pb-4 text-[15px] leading-[1.55] text-white/75 3xl:text-[17px]">{it.body}</p>
                        </div>
                      </div>
                    </li>
                  );
                })}
              </ol>
            </div>
          </div>

          {/* the panel itself, flush with the screen edge at real size, hanging from the menu bar */}
          <div
            className="absolute right-0 w-[380px] transition-opacity duration-300"
            style={{ top: 6, bottom: 28, opacity: open ? 0 : 1 }}
          >
            <Panel focus={ITEMS[active].key} autoplay={ITEMS[active].key === "agent"} className="h-full" />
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
              <div className="panel relative mt-6 overflow-hidden rounded-[24px] px-4 py-3.5 sm:px-5 sm:py-4">
                <div aria-hidden className="grain absolute inset-0" />
                <div className="relative">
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
