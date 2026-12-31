"use client";

import { useEffect, useRef, useState } from "react";
import { AnimatePresence, motion } from "motion/react";
import { useReduced } from "@/lib/useReduced";
import { ICalendar, ICheck, IVideo } from "./panel/icons";
import { Ring } from "./panel/Tasks";
import { useToday } from "./panel/state";
import { useSeen } from "./QuickAdd";
import "./sections-new.css";

/**
 * The menu bar, enlarged, and the last 15 minutes before a call. One number, `t` in minutes after 13:45,
 * drives the ring round the icon (Mark.swift), the clock, the first line of the panel and the meeting's row.
 */

const SPAN = 15;
const PLAY = 3600;

export function NextCall() {
  const reduce = useReduced();
  const today = useToday();
  const root = useRef<HTMLElement>(null);
  const range = useRef<HTMLInputElement>(null);
  const join = useRef<HTMLButtonElement>(null);
  const seen = useSeen(root);
  const [t, setT] = useState(9);
  const [call, setCall] = useState(false);
  const mine = useRef(false);

  // Runs once by itself each time it comes on screen, until the visitor moves the time.
  useEffect(() => {
    if (reduce || mine.current || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    setT(0);
    if (!seen) return;
    let raf = 0;
    const start = performance.now() + 250;
    const step = (now: number) => {
      if (mine.current) return;
      const p = Math.min(1, Math.max(0, (now - start) / PLAY));
      setT(p * SPAN);
      if (p < 1) raf = requestAnimationFrame(step);
    };
    raf = requestAnimationFrame(step);
    return () => cancelAnimationFrame(raf);
  }, [seen, reduce]);

  useEffect(() => {
    if (!seen) setCall(false);
  }, [seen]);

  const set = (v: number) => {
    mine.current = true;
    setT(Math.min(SPAN, Math.max(0, v)));
  };
  const point = (e: React.PointerEvent) => {
    if (e.pointerType !== "mouse" && !e.currentTarget.hasPointerCapture(e.pointerId)) return;
    const box = range.current!.getBoundingClientRect();
    set(((e.clientX - box.left) / box.width) * SPAN);
  };
  const leave = () => {
    setCall(false);
    join.current?.focus({ preventScroll: true });
  };

  const live = t >= SPAN - 0.01;
  const minute = live ? SPAN : Math.floor(t);
  const clock = live ? "14:00" : `13:${45 + minute}`;
  const left = Math.max(1, Math.round(SPAN - t));
  const day = today ? today.toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric" }).replace(",", "") : "Thu Dec 31";

  return (
    <section ref={root} id="next-call" aria-labelledby="next-call-title" className="nc" data-live={live || undefined}>
      <div aria-hidden className="nc-light" />
      <div aria-hidden className="nc-light nc-light-live" />

      <div aria-hidden className="nc-bar">
        <span className="nc-icon">
          <MeetingMark ring={t / SPAN} live={live} />
        </span>
        <Icons />
        <span className="nc-clock">
          <span>{day}</span> {clock}
        </span>
      </div>

      <div className="nc-stage">
        <div className="nc-words">
          <h2 id="next-call-title" className="text-balance text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px] 3xl:text-[60px]">
            Your next call. <span className="text-white/55">One click.</span>
          </h2>
          <p className="mt-5 max-w-[400px] text-[16px] leading-[1.6] text-white/70 max-md:mx-auto">A ring fills around the icon, and turns green when the call starts.</p>
        </div>

        <div className="nc-panel panel">
          <div aria-hidden className="grain absolute inset-0" />
          <div className="nc-body" data-blur={call || undefined}>
            <p className="nc-line">
              You have{" "}
              <b>
                <ICalendar size={17} strokeWidth={1.7} /> 1 meeting
              </b>{" "}
              and{" "}
              <b>
                <ICheck size={17} strokeWidth={1.7} /> 3 tasks
              </b>{" "}
              today. <b className="nc-title">Call with Halo</b> {live ? "is on now." : <>starts in <span className="nc-min">{left} min.</span></>}
            </p>
            <h3>Today</h3>
            <ul>
              <li>
                <span className="nc-lead"><Ring progress={0} done={false} size={15} /></span>
                <span className="nc-name">Send Northwind invoice</span>
                <span className="nc-time">Today</span>
              </li>
              <li data-next>
                <span className="nc-lead"><i /></span>
                <span className="nc-name">Call with Halo</span>
                <button ref={join} type="button" className="nc-join" onClick={() => setCall(true)} aria-label="Join Call with Halo">
                  Join
                </button>
                <span className="nc-time" data-now={live || undefined}>{live ? "Now" : "14:00"}</span>
              </li>
            </ul>
          </div>
        </div>

        <AnimatePresence>
          {call && (
            <motion.div
              role="dialog"
              aria-label="Call with Halo"
              className="nc-call"
              initial={{ opacity: 0, scale: 0.94, y: 14 }}
              animate={{ opacity: 1, scale: 1, y: 0 }}
              exit={{ opacity: 0, scale: 0.96, transition: { duration: 0.14 } }}
              transition={reduce ? { duration: 0 } : { type: "spring", stiffness: 420, damping: 34 }}
              onKeyDown={(e) => {
                if (e.key !== "Escape") return;
                e.stopPropagation();
                leave();
              }}
            >
              <div className="nc-call-bar">
                <span aria-hidden><i /><i /><i /></span>
                Call with Halo
              </div>
              <div className="nc-call-people" aria-hidden>
                <span data-who="halo"><b>H</b>Halo</span>
                <span data-who="you"><b>A</b>You</span>
              </div>
              <div className="nc-call-foot">
                <span><IVideo size={17} /> You are in</span>
                <button type="button" autoFocus onClick={leave}>Leave</button>
              </div>
            </motion.div>
          )}
        </AnimatePresence>
      </div>

      <div
        className="nc-strip"
        onPointerDown={(e) => {
          if (e.pointerType === "mouse") return;
          e.currentTarget.setPointerCapture(e.pointerId);
          const box = range.current!.getBoundingClientRect();
          set(((e.clientX - box.left) / box.width) * SPAN);
        }}
        onPointerMove={point}
      >
        <div className="nc-track">
          <Ticks />
          <div className="nc-gone" style={{ clipPath: `inset(-20px ${100 - (t / SPAN) * 100}% -20px 0)` }}>
            <Ticks />
          </div>
          <div aria-hidden className="nc-head" style={{ transform: `translateX(${(t / SPAN) * 100}%)` }}>
            <i />
          </div>
          <input
            ref={range}
            type="range"
            min={0}
            max={SPAN}
            step={0.05}
            value={t}
            aria-label="Time before the call"
            aria-valuetext={live ? "14:00, the call is on now" : `${clock}, ${left} minutes left`}
            onChange={(e) => set(Number(e.target.value))}
            onKeyDown={(e) => {
              const by = { ArrowRight: 1, ArrowUp: 1, ArrowLeft: -1, ArrowDown: -1 }[e.key];
              if (!by) return;
              e.preventDefault();
              set(Math.round(t) + by);
            }}
          />
        </div>
        <div aria-hidden className="nc-event">Call<span>&nbsp;with Halo</span></div>
        <div aria-hidden className="nc-hours">
          <span>13:45</span>
          <span>13:50</span>
          <span>13:55</span>
          <span>14:00</span>
        </div>
      </div>
    </section>
  );
}

/** Mark.swift at 18 points: the day, its margin, and the hairline ring from twelve o'clock. */
function MeetingMark({ ring, live }: { ring: number; live: boolean }) {
  return (
    <svg viewBox="0 0 18 18">
      <path d="M10.15 2.71A6.6 6.6 0 1 0 10.15 15.29Z" fill="currentColor" />
      <path d="M11.85 2.71A6.6 6.6 0 0 1 11.85 15.29Z" fill="currentColor" fillOpacity=".5" />
      {ring > 0.002 && (
        <circle cx="9" cy="9" r="8.45" fill="none" stroke={live ? "#30d158" : "currentColor"} strokeWidth="1" strokeLinecap="round" pathLength="1" strokeDasharray={live ? undefined : `${ring} 1`} transform="rotate(-90 9 9)" />
      )}
    </svg>
  );
}

const TICKS = Array.from({ length: 61 }, (_, i) => `M${i * 10} ${i % 20 === 0 ? 0 : i % 4 === 0 ? 8 : 14}V${i % 20 === 0 ? 40 : i % 4 === 0 ? 32 : 26}`).join("");
const Ticks = () => (
  <svg aria-hidden viewBox="0 0 600 40" preserveAspectRatio="none">
    <path d={TICKS} vectorEffect="non-scaling-stroke" />
  </svg>
);

const Icons = () => (
  <span className="nc-status">
    <svg viewBox="0 0 27 13" fill="none">
      <rect x=".6" y=".6" width="22.4" height="11.8" rx="3.7" stroke="currentColor" strokeOpacity=".42" strokeWidth="1.1" />
      <rect x="2.4" y="2.4" width="14.2" height="8.2" rx="2.1" fill="currentColor" />
      <path d="M24.6 4.4c.9.2 1.5 1.1 1.5 2.1s-.6 1.9-1.5 2.1z" fill="currentColor" fillOpacity=".42" />
    </svg>
    <svg viewBox="0 0 18 14" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round">
      <path d="M2.3 5A10 10 0 0 1 15.7 5M4.7 7.8a6.4 6.4 0 0 1 8.6 0" />
      <path d="M9 12.7 7 10.3a3 3 0 0 1 4 0z" fill="currentColor" strokeWidth="1.2" strokeLinejoin="round" />
    </svg>
    <svg viewBox="0 0 17 14" fill="none" stroke="currentColor" strokeWidth="1.25">
      <rect x=".9" y=".9" width="15.2" height="5.2" rx="2.6" />
      <rect x=".9" y="7.9" width="15.2" height="5.2" rx="2.6" />
      <circle cx="4.4" cy="3.5" r="1.6" fill="currentColor" stroke="none" />
      <circle cx="12.6" cy="10.5" r="1.6" fill="currentColor" stroke="none" />
    </svg>
  </span>
);
