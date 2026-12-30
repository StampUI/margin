"use client";

import { useRef, useState } from "react";
import { AnimatePresence, motion, useMotionValueEvent, useScroll } from "motion/react";
import { Ring } from "./panel/Tasks";

const DAYS = 12;
const HALO = { id: "halo", title: "Logo for Halo" };
const TODAY = { id: "nw", title: "Northwind website" };
// One new thing lands each day and pushes older things down.
const ARRIVALS = ["Renew domains", "Conference talk", "Portfolio refresh", "Try the new camera", "Book flights", "Update invoices"].map((title, i) => ({
  id: `a${i}`,
  title,
}));

function listFor(day: number) {
  const fresh = ARRIVALS.slice(0, Math.min(day, ARRIVALS.length)).reverse();
  return day >= 7 ? [TODAY, HALO, ...fresh] : [TODAY, ...fresh, HALO];
}

function caption(day: number) {
  if (day === 0) return "You promise Halo a logo. It goes on the list.";
  if (day < 4) return "Newer things land on top. It moves down a row each day.";
  if (day < 7) return "It slips out of view. Most lists stop here.";
  return "A week untouched, and it comes back, with its age beside it.";
}

export function Resurface() {
  return (
    <section id="resurfacing" aria-label="Resurfacing" className="relative scroll-mt-[var(--menubar-h)] bg-ink">
      <div className="motion-reduce:hidden">
        <Scrubbed />
      </div>
      <div className="hidden motion-reduce:block">
        <Still />
      </div>
    </section>
  );
}

function Intro() {
  return (
    <div>
      <p className="text-[12.5px] font-medium tracking-[0.02em] text-[#F0A283]">Resurfacing</p>
      <h2 className="mt-3 text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] text-balance sm:text-[52px]">
        Nothing big <span className="text-white/55">gets buried.</span>
      </h2>
      <p className="mt-5 max-w-[460px] text-[16px] leading-[1.6] text-white/75">
        Overdue and due today come first. Then the one task you have not touched for the longest time, seven days or more, rises with its age beside it.
        One at a time, so it stays a nudge.
      </p>
    </div>
  );
}

function Scrubbed() {
  const ref = useRef<HTMLDivElement>(null);
  const [day, setDay] = useState(0);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end end"] });
  useMotionValueEvent(scrollYProgress, "change", (p) => {
    const d = Math.max(0, Math.min(DAYS, Math.round(p * 1.15 * DAYS)));
    setDay((x) => (x === d ? x : d));
  });
  return (
    <div ref={ref} className="relative h-[320vh]">
      <div className="sticky top-[var(--menubar-h)] flex h-[calc(100svh-var(--menubar-h))] items-center overflow-hidden">
        <Glow on={day >= 7} />
        <Stage day={day} />
      </div>
    </div>
  );
}

function Still() {
  return (
    <div className="relative overflow-hidden py-28">
      <Glow on />
      <Stage day={DAYS} />
    </div>
  );
}

function Glow({ on }: { on: boolean }) {
  return (
    <>
      <div
        aria-hidden
        className="absolute inset-0 transition-opacity duration-[1400ms]"
        style={{ opacity: on ? 1 : 0, background: "radial-gradient(60% 55% at 72% 50%, rgba(217,119,87,.28), rgba(217,119,87,0) 70%)" }}
      />
      <div
        aria-hidden
        className="absolute inset-0 transition-opacity duration-[1400ms]"
        style={{ opacity: on ? 0 : 1, background: "radial-gradient(60% 55% at 72% 50%, rgba(80,110,160,.14), rgba(80,110,160,0) 70%)" }}
      />
      <div aria-hidden className="grain absolute inset-0" />
    </>
  );
}

function Stage({ day }: { day: number }) {
  const list = listFor(day);
  const risen = day >= 7;
  const ROWS = 5;
  const ROW = 46;
  return (
    <div className="relative mx-auto grid w-full max-w-[1180px] items-center gap-10 px-5 sm:px-10 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)] lg:gap-16">
      <div>
        <Intro />
        <div className="mt-8 hidden lg:block">
          <DayCounter day={day} />
        </div>
      </div>
      <div className="flex flex-col items-center">
        <div className="mb-5 lg:hidden">
          <DayCounter day={day} compact />
        </div>
        <div className="glass w-full max-w-[440px] rounded-[24px] p-3.5">
          <p className="px-2 pt-1 pb-2 text-[12px] font-medium text-dim">Tasks</p>
          <div className="relative overflow-hidden" style={{ height: ROWS * ROW + 22 }}>
            <ul className="relative">
              <AnimatePresence initial={false}>
                {list.map((t, i) => {
                  const isHalo = t.id === HALO.id;
                  const fade = isHalo && !risen ? Math.max(0.35, 1 - day * 0.1) : 1;
                  const vis = i < ROWS ? fade : i === ROWS ? fade * 0.6 : 0;
                  return (
                    <motion.li
                      key={t.id}
                      layout="position"
                      initial={{ opacity: 0, y: -12 }}
                      animate={{ opacity: vis, y: 0 }}
                      exit={{ opacity: 0 }}
                      transition={{ type: "spring", stiffness: 260, damping: 32 }}
                      className="relative flex items-center gap-3 rounded-[12px] px-2.5"
                      style={{ height: ROW }}
                    >
                      {isHalo && risen && (
                        <motion.span
                          layoutId="halo-glow"
                          aria-hidden
                          className="absolute inset-0 rounded-[12px] border border-[#D97757]/40 bg-[#D97757]/[.1] shadow-[0_0_40px_-6px_rgba(217,119,87,.45)]"
                        />
                      )}
                      <span className="relative">
                        <Ring progress={t.id === TODAY.id ? 1 / 3 : 0} done={false} size={20} />
                      </span>
                      <span className={`relative flex-1 truncate text-[15px] ${isHalo && !risen ? "text-dim" : "text-white"}`}>{t.title}</span>
                      {t.id === TODAY.id && <span className="relative text-[12.5px] text-[#F0A283]">Today</span>}
                      {isHalo && risen && (
                        <motion.span
                          initial={{ opacity: 0, scale: 0.8 }}
                          animate={{ opacity: 1, scale: 1 }}
                          className="relative rounded-[5px] bg-[#D97757]/20 px-1.5 py-px font-mono text-[12px] font-medium text-[#F6B49A] tabular-nums"
                        >
                          {day}d
                        </motion.span>
                      )}
                    </motion.li>
                  );
                })}
              </AnimatePresence>
            </ul>
            <div aria-hidden className="pointer-events-none absolute inset-x-0 bottom-0 h-16 bg-gradient-to-t from-[rgb(18,19,21)] to-transparent" />
          </div>
        </div>
        <p className="mt-5 min-h-[48px] max-w-[440px] text-center text-[15px] leading-[1.55] text-white/75" aria-live="polite">
          {caption(day)}
        </p>
      </div>
    </div>
  );
}

function DayCounter({ day, compact = false }: { day: number; compact?: boolean }) {
  return (
    <div aria-hidden>
      <p className={`font-semibold tracking-[-0.035em] tabular-nums whitespace-nowrap ${compact ? "text-center text-[30px]" : "text-[52px] leading-none xl:text-[60px]"}`}>
        <span className="text-white">Day {day}</span> <span className="text-white/35">untouched</span>
      </p>
      <div className={`mt-5 flex gap-[6px] ${compact ? "justify-center" : ""}`}>
        {Array.from({ length: DAYS + 1 }, (_, i) => (
          <span
            key={i}
            className={`${compact ? "h-5" : "h-8"} w-[4px] rounded-full transition-colors duration-300`}
            style={{ background: i > day ? "rgba(255,255,255,.12)" : i >= 7 ? "#D97757" : "rgba(255,255,255,.7)" }}
          />
        ))}
      </div>
    </div>
  );
}
