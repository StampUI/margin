"use client";

import { useRef } from "react";
import { motion, useScroll, useTransform, type MotionValue } from "motion/react";
import { useReduced } from "@/lib/useReduced";

const LINES = [
  "What is due today always finds you.",
  "The big things stay quiet until they are late.",
  "Margin keeps your day in one place and brings them back.",
];

const TYPE = "text-[clamp(34px,5.2vw,72px)] leading-[1.06] font-semibold tracking-[-0.035em] text-balance text-white";

/** One statement owns the screen at a time. Each exists once in the DOM. */
export function Statements() {
  const reduce = useReduced();
  return (
    <section
      aria-label="Why Margin"
      className="relative"
      style={{ background: "linear-gradient(180deg, #080f1a 0%, #070c14 55%, #060708 100%)" }}
    >
      {reduce ? <Still /> : <Scrolled />}
    </section>
  );
}

function Still() {
  return (
    <div className="mx-auto max-w-[1040px] space-y-16 px-6 py-32 text-center sm:space-y-24 sm:py-44">
      {LINES.map((l) => (
        <p key={l} className={TYPE}>
          {l}
        </p>
      ))}
    </div>
  );
}

function Scrolled() {
  const ref = useRef<HTMLDivElement>(null);
  const { scrollYProgress: p } = useScroll({ target: ref, offset: ["start 0.35", "end end"] });
  const glow = useTransform(p, [0, 1], [1, 0.15]);
  return (
    <div ref={ref} className="relative" style={{ height: `${LINES.length * 95 + 100}vh` }}>
      <div className="sticky top-0 h-svh overflow-hidden">
        {/* the hero light carries on behind the words and slowly dims */}
        <div aria-hidden className="absolute inset-0 [mask-image:linear-gradient(180deg,transparent,#000_40%,#000_75%,transparent)]">
          <motion.div
            className="absolute inset-0"
            style={{ opacity: glow, background: "radial-gradient(70% 55% at 50% 52%, rgba(44,95,147,.32), rgba(20,48,79,.12) 50%, transparent 75%)" }}
          />
          <div className="grain absolute inset-0" />
        </div>
        {LINES.map((l, i) => (
          <Line key={l} text={l} i={i} n={LINES.length} p={p} />
        ))}
      </div>
    </div>
  );
}

function Line({ text, i, n, p }: { text: string; i: number; n: number; p: MotionValue<number> }) {
  const a = i / n;
  const b = (i + 1) / n;
  const L = b - a;
  const last = i === n - 1;
  // in, hold, out. Neighbours meet at opacity 0, so two never share the screen.
  const keys = last ? [a, a + 0.2 * L] : [a, a + 0.2 * L, b - 0.17 * L, b];
  const opacity = useTransform(p, keys, last ? [0, 1] : [0, 1, 1, 0]);
  const y = useTransform(p, keys, last ? [56, 0] : [56, 0, 0, -56]);
  const blur = useTransform(p, keys, last ? [12, 0] : [12, 0, 0, 12]);
  const filter = useTransform(blur, (v) => (v < 0.05 ? "none" : `blur(${v.toFixed(2)}px)`));
  const visibility = useTransform(opacity, (o) => (o < 0.005 ? "hidden" : "visible"));
  const words = text.split(" ");
  const lit0 = a + 0.08 * L;
  const lit1 = a + (last ? 0.55 : 0.62) * L;

  return (
    <div className="pointer-events-none absolute inset-0 flex items-center justify-center px-6">
      <motion.p style={{ opacity, y, filter, visibility }} className={`pointer-events-auto max-w-[min(1040px,92vw)] text-center ${TYPE}`}>
        {words.map((w, j) => (
          <Word key={j} p={p} from={lit0 + ((lit1 - lit0) * j) / words.length} to={lit0 + ((lit1 - lit0) * (j + 1.6)) / words.length} last={j === words.length - 1}>
            {w}
          </Word>
        ))}
      </motion.p>
    </div>
  );
}

function Word({ p, from, to, last, children }: { p: MotionValue<number>; from: number; to: number; last: boolean; children: string }) {
  const opacity = useTransform(p, [from, to], [0.18, 1]);
  return (
    <>
      <motion.span style={{ opacity }}>{children}</motion.span>
      {last ? null : " "}
    </>
  );
}
