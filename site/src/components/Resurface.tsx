"use client";

import { useRef, useState } from "react";
import { AnimatePresence, LayoutGroup, motion, useMotionValueEvent, useScroll, useTransform, type MotionValue } from "motion/react";
import { Ring } from "./panel/Tasks";
import { useSceneLight } from "@/lib/sceneLight";

/** One story: you add it, newer things bury it, Margin brings it back with its age. */
const STEPS = [
  { day: "Day 1.", line: "You add it." },
  { day: "Day 4.", line: "Newer things bury it." },
  { day: "Day 12.", line: "Margin brings it back." },
] as const;

const HALO = "Logo for Halo";
const START = ["Renew domains", "Conference talk", "Portfolio refresh", "Try the new camera", "Book flights"];
const NEWER = ["Update invoices", "Call the printer", "Plan the offsite", "Send the proposal", "Order business cards"];
const ROWS = 6;
const ROW = 60;

const BLUE = "radial-gradient(90% 80% at 75% 35%, #2c5f93 0%, #14304f 45%, #070a10 100%)";
const WARM = "radial-gradient(90% 80% at 75% 35%, #9a5634 0%, #4a2618 45%, #0c0807 100%)";

/** The list on a given step; during step 1, `newer` of the newer tasks have landed on top. */
function listFor(step: number, newer: number): string[] {
  if (step === 0) return [HALO, ...START];
  const fresh = NEWER.slice(0, step === 1 ? newer : NEWER.length).reverse();
  return step === 1 ? [...fresh, HALO, ...START] : [HALO, ...fresh, ...START];
}

export function Resurface() {
  return (
    <section id="resurfacing" aria-labelledby="resurfacing-title" className="relative scroll-mt-[var(--menubar-h)] bg-ink">
      <div className="hidden lg:motion-safe:block">
        <Scrubbed />
      </div>
      <div className="lg:motion-safe:hidden">
        <Stacked />
      </div>
    </section>
  );
}

function Headline({ id }: { id?: string }) {
  return (
    <div>
      <p className="text-[12.5px] font-medium tracking-[0.02em] text-[#F0A283]">Resurfacing</p>
      <h2 id={id} className="mt-3 text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] text-balance sm:text-[46px]">
        Nothing big <span className="text-white/55">gets buried.</span>
      </h2>
    </div>
  );
}

const RULE = "Overdue and due today come first. Then the one task untouched for 7 days or more.";

function Scrubbed() {
  const ref = useRef<HTMLDivElement>(null);
  const [state, setState] = useState({ step: 0, newer: 0 });
  const { scrollYProgress: p } = useScroll({ target: ref, offset: ["start start", "end end"] });
  useMotionValueEvent(p, "change", (v) => {
    const step = v < 0.24 ? 0 : v < 0.62 ? 1 : 2;
    const newer = step === 1 ? Math.min(NEWER.length, 1 + Math.floor(((v - 0.24) / 0.3) * NEWER.length)) : 0;
    setState((s) => (s.step === step && s.newer === newer ? s : { step, newer }));
  });
  const warm = useTransform(p, [0.6, 0.7], [0, 1]);
  const { scrollYProgress: around } = useScroll({ target: ref, offset: ["start end", "end start"] });
  const light = useSceneLight(ref, around);

  return (
    <div ref={ref} className="relative h-[380vh]">
      <div className="sticky top-[var(--menubar-h)] h-[calc(100svh-var(--menubar-h))] overflow-hidden">
        <Atmosphere warm={warm} light={light} />
        <div className="relative mx-auto grid h-full max-w-[1240px] grid-cols-[minmax(0,1fr)_minmax(0,1fr)] items-center gap-16 px-10">
          <div>
            <Headline id="resurfacing-title" />
            <div className="relative mt-14 min-h-[2.3em] text-[clamp(38px,4.2vw,62px)] leading-[1.05] font-semibold tracking-[-0.035em]" aria-live="polite">
              <AnimatePresence mode="wait" initial={false}>
                <motion.p
                  key={state.step}
                  initial={{ opacity: 0, y: 26, filter: "blur(8px)" }}
                  animate={{ opacity: 1, y: 0, filter: "blur(0px)", transitionEnd: { filter: "none" } }}
                  exit={{ opacity: 0, y: -26, filter: "blur(8px)" }}
                  transition={{ duration: 0.32, ease: [0.22, 1, 0.36, 1] }}
                >
                  <span className={state.step === 2 ? "text-[#F6B49A]" : "text-[#9cc4ff]"}>{STEPS[state.step].day}</span>{" "}
                  <span className="text-white">{STEPS[state.step].line}</span>
                </motion.p>
              </AnimatePresence>
            </div>
            <Dots step={state.step} />
            <p className="mt-10 max-w-[400px] text-[14.5px] leading-[1.55] text-white/60">{RULE}</p>
          </div>
          <div className="flex justify-center">
            <List items={listFor(state.step, state.newer)} step={state.step} />
          </div>
        </div>
      </div>
    </div>
  );
}

/** Blue while the task sinks, warming to orange as it rises. Lit only while the scene is on screen. */
function Atmosphere({ warm, light }: { warm: MotionValue<number>; light: MotionValue<number> }) {
  const cool = useTransform(warm, (w) => 1 - w);
  return (
    <>
      <motion.div aria-hidden className="absolute inset-0" style={{ opacity: light }}>
        <motion.div className="absolute inset-0" style={{ background: BLUE, opacity: cool }} />
        <motion.div className="absolute inset-0" style={{ background: WARM, opacity: warm }} />
        <div className="grain absolute inset-0" />
      </motion.div>
    </>
  );
}

function Dots({ step }: { step: number }) {
  return (
    <div aria-hidden className="mt-8 flex items-center gap-2">
      {STEPS.map((_, i) => (
        <span
          key={i}
          className="h-[3px] rounded-full transition-all duration-500"
          style={{ width: i === step ? 36 : 14, background: i === step ? (step === 2 ? "#D97757" : "#9cc4ff") : "rgba(255,255,255,.22)" }}
        />
      ))}
    </div>
  );
}

/** The panel's task list, large. The same task stays tinted so the eye can follow it. */
function List({ items, step, size = "lg" }: { items: string[]; step: number; size?: "lg" | "sm" }) {
  const lg = size === "lg";
  const row = lg ? ROW : 44;
  const risen = step === 2;
  return (
    <div className={`panel relative w-full overflow-hidden rounded-[26px] ${lg ? "max-w-[500px] px-4 pt-4 pb-2" : "px-3 pt-3 pb-1.5"}`}>
      <div aria-hidden className="grain absolute inset-0" />
      <p className={`relative px-2.5 pb-2 font-medium text-white/65 ${lg ? "text-[13px]" : "text-[11.5px]"}`}>
        Tasks <span className="ml-1 text-white/40 tabular-nums">{items.length}</span>
      </p>
      <div
        className={`relative overflow-hidden ${lg || items.length > ROWS ? "[mask-image:linear-gradient(180deg,#000_70%,transparent)]" : ""}`}
        style={{ height: (lg ? ROWS : Math.min(ROWS, items.length)) * row - (lg ? 8 : 0) }}
      >
        <LayoutGroup>
          <ul>
            <AnimatePresence initial={false}>
              {items.slice(0, ROWS + 1).map((t, i) => {
                const halo = t === HALO;
                const sunk = halo && step === 1;
                return (
                  <motion.li
                    key={t}
                    layout="position"
                    initial={{ opacity: 0, y: -14 }}
                    animate={{ opacity: sunk ? 0.55 : 1, y: 0 }}
                    exit={{ opacity: 0 }}
                    transition={halo && risen ? { type: "spring", stiffness: 80, damping: 17 } : { type: "spring", stiffness: 260, damping: 32 }}
                    className={`relative flex items-center rounded-[14px] ${lg ? "gap-3.5 px-3" : "gap-3 px-2.5"}`}
                    style={{ height: row, zIndex: halo ? 2 : 1 }}
                  >
                    {halo && (
                      <span
                        aria-hidden
                        className="absolute inset-0 rounded-[14px] transition-[background-color,box-shadow] duration-700"
                        style={{
                          background: risen ? "rgba(217,119,87,.16)" : "rgba(120,170,240,.13)",
                          boxShadow: risen ? "0 0 46px -8px rgba(217,119,87,.55)" : "none",
                        }}
                      />
                    )}
                    <span className="relative">
                      <Ring progress={0} done={false} size={lg ? 22 : 18} />
                    </span>
                    <span className={`relative flex-1 truncate ${lg ? "text-[18px]" : "text-[14px]"} ${halo ? "font-medium text-white" : "text-white/80"}`}>{t}</span>
                    {halo && step === 0 && <span className={`relative text-white/50 ${lg ? "text-[13px]" : "text-[11.5px]"}`}>New</span>}
                    {halo && risen && (
                      <motion.span
                        initial={{ opacity: 0, scale: 0.7 }}
                        animate={{ opacity: 1, scale: 1 }}
                        transition={{ delay: 0.45, type: "spring", stiffness: 300, damping: 20 }}
                        className={`relative rounded-[6px] bg-[#D97757]/20 px-1.5 py-px font-mono font-medium text-[#F6B49A] tabular-nums ${lg ? "text-[13.5px]" : "text-[11.5px]"}`}
                      >
                        12d
                      </motion.span>
                    )}
                    {i >= ROWS && <span className="sr-only">more</span>}
                  </motion.li>
                );
              })}
            </AnimatePresence>
          </ul>
        </LayoutGroup>
      </div>
    </div>
  );
}

/** Phones and reduced motion: the same three steps, stacked. */
function Stacked() {
  return (
    <div className="relative overflow-hidden px-5 py-24 sm:py-32">
      <div aria-hidden className="absolute inset-0" style={{ background: "linear-gradient(180deg, #060708 0%, #0f2338 22%, #10233a 50%, #3a2014 82%, #060708 100%)" }} />
      <div aria-hidden className="grain absolute inset-0" />
      <div className="relative mx-auto max-w-[520px]">
        <Headline />
        <ol className="mt-14 space-y-16">
          {STEPS.map((s, i) => (
            <li key={s.day}>
              <p className="text-[30px] leading-[1.1] font-semibold tracking-[-0.03em] sm:text-[36px]">
                <span className={i === 2 ? "text-[#F6B49A]" : "text-[#9cc4ff]"}>{s.day}</span> <span className="text-white">{s.line}</span>
              </p>
              <div className="mt-6">
                <List items={listFor(i, NEWER.length)} step={i} size="sm" />
              </div>
            </li>
          ))}
        </ol>
        <p className="mt-12 text-[14.5px] leading-[1.55] text-white/65">{RULE}</p>
      </div>
    </div>
  );
}
