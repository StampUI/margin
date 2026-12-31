"use client";

import { useEffect, useRef, useState } from "react";
import { motion, useMotionValueEvent, useScroll, useTransform } from "motion/react";
import { useSceneLight } from "@/lib/sceneLight";
import type { SectionKey } from "./panel/Panel";
import { PanelProvider, usePanel } from "./panel/state";
import { Tasks } from "./panel/Tasks";
import { Accounts, Activity, Today } from "./panel/Sections";
import { Composer } from "./panel/Composer";
import { useDesktop } from "./Desktop";
import { useReduced } from "@/lib/useReduced";

/** The panel, one part at a time. The list stays, and the part in question stands beside it, large and sharp. */

type Item = { key: SectionKey; title: string; line: string; tint: string };

const ITEMS: Item[] = [
  {
    key: "tasks",
    title: "Tasks",
    line: "One line per task. Open it for the steps.",
    tint: "radial-gradient(90% 80% at 75% 20%, #2c5f93 0%, #14304f 45%, #070a10 100%)",
  },
  {
    key: "today",
    title: "Today",
    line: "Events and due reminders, with a Join button for calls.",
    tint: "radial-gradient(90% 80% at 75% 20%, #5a4a9a 0%, #2a2350 45%, #08080f 100%)",
  },
  {
    key: "accounts",
    title: "AI accounts",
    line: "See the quota left and when it resets.",
    tint: "radial-gradient(90% 80% at 75% 20%, #9a5634 0%, #4a2618 45%, #0c0807 100%)",
  },
  {
    key: "activity",
    title: "Activity",
    line: "Your week, hour by hour.",
    tint: "radial-gradient(90% 80% at 75% 20%, #8e2f63 0%, #43172f 45%, #0c0609 100%)",
  },
  {
    key: "agent",
    title: "Agent",
    line: "Type a small job. Claude Code or Codex runs it.",
    tint: "radial-gradient(90% 80% at 75% 20%, #1b2b52 0%, #0b1226 45%, #050608 100%)",
  },
];

function Heading() {
  return (
    <h2 className="text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] text-balance sm:text-[46px] 3xl:text-[60px]">
      Five things you check all day. <span className="text-white/55">One click away.</span>
    </h2>
  );
}

export function Story() {
  const reduce = useReduced();
  const { wide } = useDesktop();
  return (
    <section id="tour" aria-label="Tour of the panel" className="relative scroll-mt-0 bg-ink">
      <PanelProvider>
        <OpenFirst />
        {!wide ? <Swipe /> : reduce ? <Quiet /> : <Pinned />}
      </PanelProvider>
    </section>
  );
}

/** The first task shows its steps from the start. */
function OpenFirst() {
  const { dispatch } = usePanel();
  const done = useRef(false);
  useEffect(() => {
    if (done.current) return;
    done.current = true;
    dispatch({ type: "expand", id: "t1" });
  }, [dispatch]);
  return null;
}

function Pinned() {
  const ref = useRef<HTMLDivElement>(null);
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
  useMotionValueEvent(scrollYProgress, "change", (p) => setActive(Math.min(ITEMS.length - 1, Math.max(0, Math.floor(p * ITEMS.length * 0.999)))));

  const jump = (i: number) => {
    const el = ref.current;
    if (!el) return;
    const top = el.getBoundingClientRect().top + window.scrollY;
    const span = el.offsetHeight - window.innerHeight;
    // The answer is there at once; the page follows without passing through the parts between.
    setActive(i);
    window.scrollTo({ top: top + span * ((i + 0.5) / ITEMS.length), behavior: "instant" });
  };

  return (
    <div ref={ref} style={{ height: `${ITEMS.length * 40 + 100}vh` }} className="relative">
      <div className="sticky top-0 h-svh overflow-hidden pt-[var(--menubar-h)]">
        {/* one layer of light per part, crossfaded; it rises out of the dark as the section arrives and sinks as it leaves */}
        <motion.div aria-hidden className="absolute inset-0" style={{ opacity: light, maskImage: mask, WebkitMaskImage: mask }}>
          {ITEMS.map((it, i) => (
            <div key={it.key} className="absolute inset-0 transition-opacity duration-700 ease-out" style={{ background: it.tint, opacity: active === i ? 1 : 0 }} />
          ))}
          <div className="grain absolute inset-0" />
        </motion.div>
        <Parts active={active} pick={jump} />
      </div>
    </div>
  );
}

/** Reduced motion: the same view without the scroll. Every sentence is there, and the list changes the part. */
function Quiet() {
  const [active, setActive] = useState(0);
  return (
    <div className="relative min-h-svh overflow-hidden py-16">
      <div aria-hidden className="absolute inset-0 [mask-image:linear-gradient(180deg,transparent,#000_35%,#000_65%,transparent)]" style={{ background: ITEMS[active].tint }} />
      <div className="relative grid min-h-[calc(100svh-128px)]">
        <Parts active={active} pick={setActive} all />
      </div>
    </div>
  );
}

function Parts({ active, pick, all }: { active: number; pick: (i: number) => void; all?: boolean }) {
  return (
    <div className="tour relative">
      <div>
        <Heading />
        <ol className="tour-list mt-9 border-t border-white/10" data-all={all}>
          {ITEMS.map((it, i) => (
            <li key={it.key} data-on={i === active} className="border-b border-white/10">
              <button type="button" onClick={() => pick(i)} aria-current={i === active ? "step" : undefined}>
                <span className="block text-[19px] font-medium tracking-[-0.01em] 3xl:text-[22px]">{it.title}</span>
                <span className="tour-line">
                  <span className="block overflow-hidden text-[16px] leading-[1.5] text-white/75 3xl:text-[18px]"><span className="block pt-1">{it.line}</span></span>
                </span>
              </button>
            </li>
          ))}
        </ol>
      </div>
      <div className="tour-deck">
        {ITEMS.map((it, i) => (
          <div key={it.key} className="tour-part" data-at={i === active ? "now" : i < active ? "past" : "next"} inert={i !== active}>
            <Card item={it} play={i === active} />
          </div>
        ))}
      </div>
    </div>
  );
}

function Card({ item, play }: { item: Item; play?: boolean }) {
  return (
    <div className="tour-card panel" data-part={item.key}>
      <div aria-hidden className="grain absolute inset-0" />
      <h3 className="relative">{item.title}</h3>
      <div className="relative">
        <Part k={item.key} play={play} />
      </div>
    </div>
  );
}

function Part({ k, play }: { k: SectionKey; play?: boolean }) {
  if (k === "tasks") return <Tasks />;
  if (k === "today") return <Today />;
  if (k === "accounts") return <Accounts />;
  if (k === "activity") return <Activity />;
  return <Composer autoplay={play} />;
}

/** Phones, and the page before its JavaScript: one part to a swipe, with the names above. */
function Swipe() {
  const row = useRef<HTMLOListElement>(null);
  const [active, setActive] = useState(0);
  const onScroll = () => {
    const el = row.current;
    if (!el) return;
    const mid = el.scrollLeft + el.clientWidth / 2;
    const at = Array.from(el.children as HTMLCollectionOf<HTMLElement>).map((c) => Math.abs(c.offsetLeft + c.offsetWidth / 2 - el.offsetLeft - mid));
    setActive(at.indexOf(Math.min(...at)));
  };
  const go = (i: number) => {
    const el = row.current;
    const c = el?.children[i] as HTMLElement | undefined;
    if (el && c) el.scrollTo({ left: c.offsetLeft - el.offsetLeft - (el.clientWidth - c.offsetWidth) / 2, behavior: "smooth" });
  };
  return (
    <div className="relative flex min-h-svh flex-col justify-center overflow-hidden py-16">
      <div aria-hidden className="absolute inset-0 [mask-image:linear-gradient(180deg,transparent,#000_35%,#000_65%,transparent)]">
        {ITEMS.map((it, i) => (
          <div key={it.key} className="absolute inset-0 transition-opacity duration-700" style={{ background: it.tint, opacity: active === i ? 1 : 0 }} />
        ))}
      </div>
      <div className="relative mx-auto w-full max-w-[640px] px-5 text-center">
        <Heading />
      </div>
      <nav aria-label="Parts of the panel" className="tour-tabs relative mt-7 w-full">
        {ITEMS.map((it, i) => (
          <button key={it.key} type="button" onClick={() => go(i)} aria-current={i === active ? "true" : undefined}>
            {it.title}
          </button>
        ))}
      </nav>
      <ol ref={row} onScroll={onScroll} className="tour-row relative mt-2 h-[460px]">
        {ITEMS.map((it, i) => (
          <li key={it.key}>
            <p className="mb-4 px-2 text-center text-[16px] leading-[1.5] text-balance text-white/80">{it.line}</p>
            <Card item={it} play={i === active && active > 0} />
          </li>
        ))}
      </ol>
    </div>
  );
}
