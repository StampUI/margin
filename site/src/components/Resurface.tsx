"use client";

import { useCallback, useEffect, useRef } from "react";
import { motion, useMotionValueEvent, useScroll, useSpring, useTransform, type MotionValue } from "motion/react";
import { useReduced } from "@/lib/useReduced";
import { Ring } from "./panel/Tasks";

/**
 * The tunnel. Tasks stand one behind another like sheets of glass. Newer ones land in front and push
 * "Logo for Halo" back into the fog. Then it catches the light and comes forward through them.
 *
 * The depth is worked out here and drawn with flat transforms. Every sheet is laid out at the largest size it
 * ever has and only shrinks from there, so text stays sharp, and nothing is blurred or laid out while scrolling.
 */

type Sheet = { title: string; label?: string; halo?: boolean; slot?: number; lands?: number; steps: [string, boolean][] };

const SHEETS: Sheet[] = [
  { title: "Logo for Halo", halo: true, slot: 0, steps: [["Sketches", true], ["Wordmark", false], ["Colours", false]] },
  { title: "Renew domains", label: "Tomorrow", slot: 1, steps: [["halo.dev", true], ["northwind.co", false]] },
  { title: "Conference talk", label: "Tue", slot: 2, steps: [["Outline", true], ["Slides", true], ["Rehearse", false]] },
  { title: "Portfolio refresh", slot: 3, steps: [["Pick projects", false], ["Write cases", false]] },
  { title: "Book flights", label: "Mon", slot: 4, steps: [["Compare times", true], ["Pick seats", false]] },
  { title: "Update invoices", label: "Fri", lands: 0, steps: [["Northwind", true], ["Halo", false], ["Send both", false]] },
  { title: "Call the printer", lands: 1, steps: [["Paper samples", false], ["Ask for a quote", false]] },
  { title: "Plan the offsite", label: "Jan 8", lands: 2, steps: [["Venue", true], ["Agenda", false], ["Invites", false]] },
  { title: "Send the proposal", label: "Today", lands: 3, steps: [["Draft", true], ["Pricing", true], ["Read it once more", false]] },
];
const NEWER = 4;

// Timeline, as shares of the pinned scroll.
const LAND0 = 0.03, LAND_STEP = 0.095, LAND_DUR = 0.09;
const LIGHT = [0.44, 0.54] as const, RISE = [0.5, 0.82] as const, SWAP = 0.5;
/** Halo is laid out this much larger than the others, the size it has at the end. */
const BIG = 1.24, BIG_PHONE = 1.07;
const EYE = 900, GAP = 230;

const ease = (t: number) => t * t * (3 - 2 * t);
const clamp01 = (t: number) => Math.min(1, Math.max(0, t));
const landed = (v: number, n: number) => ease(clamp01((v - (LAND0 + n * LAND_STEP)) / LAND_DUR));

function pose(s: Sheet, v: number, stage: { w: number; h: number; phone: boolean }) {
  let after = 0, base = 0; // newer sheets that landed in front of this one, and of Halo
  for (let n = 0; n < NEWER; n++) {
    const l = landed(v, n);
    base += l;
    if (s.lands === undefined || n > s.lands) after += l;
  }
  const lit = ease(clamp01((v - LIGHT[0]) / (LIGHT[1] - LIGHT[0])));
  const rise = ease(clamp01((v - RISE[0]) / (RISE[1] - RISE[0])));
  const front = stage.phone ? -0.1 : -0.42;
  const halo = base + (front - base) * rise;
  const slot = s.halo ? halo : s.lands !== undefined ? after - (1 - landed(v, s.lands)) : (s.slot ?? 0) + after;

  // Sheets in front of Halo swing aside just before it reaches them.
  const part = !s.halo && rise > 0 && slot < base - 0.01 ? ease(clamp01((slot + 1.6 - halo) / 1.6)) : 0;
  const side = (s.lands ?? s.slot ?? 0) % 2 ? 1 : -1;

  const depth = EYE / (EYE + slot * GAP);
  const big = stage.phone ? BIG_PHONE : BIG, end = (EYE + front * GAP) / EYE;
  const size = s.halo ? Math.min(1, (depth * (1 + (big * end - 1) * rise)) / big) : depth * (1 - 0.1 * part);
  const eyeY = stage.h * (stage.phone ? 0.28 : 0.24);
  // A new sheet comes up from below the edge, solid all the way, so two texts never share a place.
  const below = slot < 0 && !s.halo ? -slot * stage.h * 0.62 : 0;
  const y = eyeY + stage.h * (stage.phone ? 0.34 : 0.4) * depth * (s.halo ? 1 - (stage.phone ? -0.16 : 0.09) * rise : 1) + below - (s.halo ? 1 - rise : 1) * clamp01(slot / 3) * 0.066 * stage.h * (stage.phone ? 0 : 1);
  const x = side * part * stage.w * (stage.phone ? 0.62 : 0.4);
  let opacity = slot <= -0.999 && !s.halo ? 0 : Math.exp(-Math.max(0, slot) * 0.36);
  if (s.halo) opacity += (1 - opacity) * lit;
  opacity *= (1 - part) ** 2 * (s.halo ? 1 : 1 - (slot > halo ? rise : 0));
  // Steps show on the front sheet only; one that gets covered loses them before the next one arrives.
  const steps = Math.max(1 - clamp01((slot - 0.25) / 0.4), s.halo ? clamp01((rise - 0.6) / 0.3) : 0);
  // A sheet that swings aside goes blank first, so nothing is written over the one that comes back.
  const text = 1 - clamp01(part * 7);
  return { x, y, size, text, steps: steps * text, turn: side * part * 7, opacity, order: Math.round(400 - slot * 30), lit, rise, spill: s.halo ? 0 : lit * Math.max(0, 1 - Math.abs(slot - halo) / 2.2) };
}

export function Resurface() {
  const reduce = useReduced();
  return (
    <section id="resurfacing" aria-labelledby="resurfacing-title" className="relative scroll-mt-0 bg-ink">
      <h2 id="resurfacing-title" className="sr-only">
        You forget it. Margin does not. A task you have not touched for 7 days or more comes back to the top.
      </h2>
      {reduce ? <Still /> : <Pinned />}
    </section>
  );
}

const TYPE = "text-center text-[34px] leading-[1.06] font-semibold tracking-[-0.035em] text-balance sm:text-[clamp(44px,4.6vw,68px)]";

/** All sheets, moved by one function that writes straight to the page. */
function useSheets() {
  const stage = useRef<HTMLDivElement>(null);
  const sheets = useRef<(HTMLDivElement | null)[]>([]);
  const last = useRef(0);
  const draw = useCallback((v: number) => {
    last.current = v;
    const el = stage.current;
    if (!el) return;
    const size = { w: el.clientWidth, h: el.clientHeight, phone: el.clientWidth < 768 };
    SHEETS.forEach((s, i) => {
      const e = sheets.current[i];
      if (!e) return;
      const p = pose(s, v, size);
      e.style.transform = `translate3d(${p.x.toFixed(2)}px, ${p.y.toFixed(2)}px, 0) rotate(${p.turn.toFixed(2)}deg) scale(${p.size.toFixed(4)})`;
      e.style.opacity = p.opacity.toFixed(3);
      e.style.visibility = p.opacity < 0.01 ? "hidden" : "visible";
      e.style.zIndex = String(p.order);
      e.style.setProperty("--lit", (s.halo ? p.lit : p.spill).toFixed(3));
      e.style.setProperty("--text", p.text.toFixed(3));
      e.style.setProperty("--steps", p.steps.toFixed(3));
      if (s.halo) e.style.setProperty("--rise", p.rise.toFixed(3));
    });
  }, []);
  useEffect(() => {
    if (!stage.current) return;
    const ro = new ResizeObserver(() => draw(last.current));
    ro.observe(stage.current);
    return () => ro.disconnect();
  }, [draw]);
  const list = (
    <div className="tunnel" aria-hidden>
      {SHEETS.map((s, i) => (
        <div key={s.title} ref={(e) => void (sheets.current[i] = e)} className="sheet" data-halo={s.halo}>
          {s.halo && <span className="sheet-glow" />}
          <span className="sheet-face" />
          <span className={s.halo ? "sheet-lit" : "sheet-spill"} />
          <span className="sheet-row">
            <Ring progress={s.steps.filter(([, d]) => d).length / s.steps.length} done={false} size={22} />
            <span className={`min-w-0 flex-1 truncate ${s.halo ? "font-medium text-white" : "text-white/80"}`}>{s.title}</span>
            {s.halo ? <span className="sheet-age">12d</span> : s.label && <span className="text-[0.72em] text-white/45">{s.label}</span>}
          </span>
          <span className="sheet-steps">
            {s.steps.map(([t, done]) => (
              <span key={t} data-done={done || undefined}><Ring progress={0} done={done} size={18} /> {t}</span>
            ))}
          </span>
        </div>
      ))}
    </div>
  );
  return { stage, draw, list };
}

function Pinned() {
  const ref = useRef<HTMLDivElement>(null);
  const { stage, draw, list } = useSheets();
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end end"] });
  const p = useSpring(scrollYProgress, { stiffness: 320, damping: 44, mass: 0.4 });
  useEffect(() => draw(p.get()), [draw, p]);
  useMotionValueEvent(p, "change", draw);
  const rise = useTransform(p, [...RISE], [0, 1]);
  const first = useTransform(p, [SWAP - 0.03, SWAP], [1, 0]);
  const second = useTransform(p, [SWAP, SWAP + 0.04], [0, 1]);
  const firstY = useTransform(p, [SWAP - 0.03, SWAP], [0, -18]);
  const secondY = useTransform(p, [SWAP, SWAP + 0.05], [18, 0]);
  // The line comes down to the card, so both end in the middle of the screen.
  const down = useTransform(p, [...RISE], ["0svh", "10svh"]);
  return (
    <div ref={ref} className="relative h-[190vh] md:h-[200vh]">
      <div ref={stage} className="sticky top-0 h-svh overflow-hidden">
        <Fog warm={rise} />
        {list}
        <motion.div aria-hidden className="tunnel-words" style={{ y: down }}>
          <motion.p className={`absolute inset-x-0 text-white/90 ${TYPE}`} style={{ opacity: first, y: firstY }}>You forget it.</motion.p>
          <motion.p className={`absolute inset-x-0 text-white ${TYPE}`} style={{ opacity: second, y: secondY }}>Margin does not.</motion.p>
        </motion.div>
      </div>
    </div>
  );
}

/** Blue fog down the tunnel; warm light where Halo is, which stays as the scene hands over to the keys. */
function Fog({ warm }: { warm: MotionValue<number> | number }) {
  return (
    <div aria-hidden className="absolute inset-0">
      <div className="tunnel-fog absolute inset-0" />
      <motion.div className="tunnel-warm absolute inset-0" style={{ opacity: warm }} />
      <div className="grain absolute inset-0" />
      <div className="tunnel-edges absolute inset-0" />
    </div>
  );
}

/** Reduced motion: the last frame, with both lines. */
function Still() {
  const { stage, draw, list } = useSheets();
  useEffect(() => draw(1), [draw]);
  return (
    <div ref={stage} className="relative h-[max(100svh,680px)] overflow-hidden">
      <Fog warm={1} />
      {list}
      <div aria-hidden className="tunnel-words">
        <p className={`text-white/55 ${TYPE}`}>You forget it.</p>
        <p className={`text-white ${TYPE}`}>Margin does not.</p>
      </div>
    </div>
  );
}
