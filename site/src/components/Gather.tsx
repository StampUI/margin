"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { motion, useMotionValue, useMotionValueEvent, useScroll, useSpring, useTransform, type MotionValue } from "motion/react";
import { useReduced } from "@/lib/useReduced";
import { CLOCK_PULSE } from "./MenuBar";

/**
 * Everything goes into the clock. Six small windows float in the hero's light; scrolling pulls them,
 * one after another, into the menu bar clock. What stays is an empty desktop and one line.
 */

type Place = [cx: number, cy: number, depth: number];
type Spec = { id: string; w: number; h: number; wide: Place; phone: Place; tilt: number; body: React.ReactNode };

const DOT = <span className="win-lights" aria-hidden><i /><i /><i /></span>;

function Chrome({ title, children, className = "" }: { title?: string; children: React.ReactNode; className?: string }) {
  return (
    <div className={`win ${className}`}>
      <div className="win-bar">
        {DOT}
        {title && <span className="win-title">{title}</span>}
      </div>
      {children}
    </div>
  );
}

const Calendar = (
  <Chrome title="Calendar">
    <div className="px-4 pt-1">
      <p className="text-[11px] font-medium text-white/45">Thursday</p>
      <p className="text-[26px] leading-none font-semibold tracking-[-0.02em] text-white">31</p>
    </div>
    <div className="relative mt-3 px-4">
      {["9", "10", "11", "12", "1", "2"].map((h) => (
        <div key={h} className="flex h-[24px] items-start gap-2 border-t border-white/[.06]">
          <span className="w-4 -translate-y-[6px] text-right text-[9px] text-white/35 tabular-nums">{h}</span>
        </div>
      ))}
      <div className="absolute top-[37px] right-4 left-10 h-[22px] rounded-[5px] bg-[#9b8cf0]/25 px-2 py-[3px] text-[10px] font-medium text-[#d6cffd] shadow-[inset_2px_0_#9b8cf0]">Design review</div>
      <div className="absolute top-[121px] right-4 left-10 h-[22px] rounded-[5px] bg-[#5a9cf0]/22 px-2 py-[3px] text-[10px] font-medium text-[#cfe2ff] shadow-[inset_2px_0_#5a9cf0]">Call with Halo</div>
    </div>
  </Chrome>
);

const Check = ({ done, children }: { done?: boolean; children: string }) => (
  <li className="flex items-center gap-2.5 py-[5px]">
    <span className={`grid size-[13px] place-items-center rounded-[4px] ${done ? "bg-white/80" : "shadow-[inset_0_0_0_1.2px_rgba(255,255,255,.35)]"}`}>
      {done && (
        <svg width="8" height="8" viewBox="0 0 8 8" fill="none" stroke="#111" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round">
          <path d="M1.5 4.2 3.2 5.8 6.5 2.2" />
        </svg>
      )}
    </span>
    <span className={done ? "text-white/40 line-through" : "text-white/85"}>{children}</span>
  </li>
);

const Notes = (
  <Chrome title="Notes">
    <div className="px-5 pt-1.5 text-[12px]">
      <p className="text-[16px] font-semibold tracking-[-0.01em] text-white">Northwind website</p>
      <p className="mt-0.5 text-[10.5px] text-white/40">Edited Tuesday</p>
      <ul className="mt-3">
        <Check done>Logo</Check>
        <Check>Landing page</Check>
        <Check>Brand kit</Check>
        <Check>Send the invoice</Check>
      </ul>
    </div>
  </Chrome>
);

const Bar = ({ v }: { v: number }) => (
  <span className="relative inline-block h-[5px] w-[64px] overflow-hidden rounded-full bg-white/10 align-middle">
    <span className="absolute inset-y-0 left-0 rounded-full bg-[#8fb8ff]" style={{ width: `${v}%` }} />
  </span>
);

const Terminal = (
  <Chrome title="zsh" className="win-term">
    <div className="space-y-[5px] px-4 pt-1.5 font-mono text-[10.5px] leading-[1.5] text-white/80">
      <p><span className="text-white/40">~ %</span> quota</p>
      <p className="flex items-center gap-2.5"><span className="w-[118px] truncate">alex@northwind.co</span><Bar v={88} /><span className="tabular-nums">88%</span><span className="text-white/40">3h 24m</span></p>
      <p className="flex items-center gap-2.5"><span className="w-[118px] truncate">studio@halo.dev</span><Bar v={80} /><span className="tabular-nums">80%</span><span className="text-white/40">1h 36m</span></p>
      <p><span className="text-white/40">~ %</span> <span className="win-caret" /></p>
    </div>
  </Chrome>
);

const Reminder = ({ children, due }: { children: string; due: string }) => (
  <li className="flex items-center gap-2.5 border-b border-white/[.06] py-[7px] last:border-0">
    <span className="size-[13px] shrink-0 rounded-full shadow-[inset_0_0_0_1.2px_rgba(255,255,255,.35)]" />
    <span className="flex-1 truncate text-white/85">{children}</span>
    <span className="text-[10px] text-white/40">{due}</span>
  </li>
);

const Reminders = (
  <Chrome title="Reminders">
    <div className="px-4 pt-1 text-[11.5px]">
      <p className="text-[18px] font-semibold tracking-[-0.01em] text-[#8fb8ff]">Today</p>
      <ul className="mt-1.5">
        <Reminder due="Today">Send Northwind invoice</Reminder>
        <Reminder due="Tomorrow">Renew domains</Reminder>
        <Reminder due="Fri">Try the new camera</Reminder>
      </ul>
    </div>
  </Chrome>
);

const Sticky = (
  <div className="win win-sticky">
    <p className="win-hand text-[19px] leading-[1.25] text-white/90">Logo for Halo</p>
    <p className="win-hand mt-1 text-[14px] text-white/45">some day...</p>
  </div>
);

const Chat = (
  <Chrome title="halo-shop">
    <div className="flex flex-col gap-2 px-3.5 pt-1.5 text-[11px] leading-[1.4]">
      <p className="max-w-[78%] self-end rounded-[12px] rounded-br-[4px] bg-white/[.12] px-2.5 py-1.5 text-white/90">Make the cart button bigger</p>
      <p className="max-w-[82%] rounded-[12px] rounded-bl-[4px] bg-white/[.06] px-2.5 py-1.5 text-white/80">I need to edit cart.tsx. Allow?</p>
      <p className="mt-0.5 flex items-center gap-1.5 text-[10.5px] text-white/55">
        <span className="win-wait" />
        Waiting for you
      </p>
    </div>
  </Chrome>
);

// The order is the order they fly; the agent that waits for you goes last.
const WINDOWS: Spec[] = [
  { id: "reminders", w: 260, h: 200, wide: [0.84, 0.48, 0.46], phone: [0.72, 0.7, 0.4], tilt: 1.5, body: Reminders },
  { id: "terminal", w: 390, h: 150, wide: [0.6, 0.34, 0.22], phone: [0.6, 0.42, 0.16], tilt: -1, body: Terminal },
  { id: "calendar", w: 260, h: 236, wide: [0.28, 0.4, 0.32], phone: [0.31, 0.27, 0.3], tilt: -2, body: Calendar },
  { id: "sticky", w: 176, h: 156, wide: [0.13, 0.7, 0.6], phone: [0.78, 0.19, 0.6], tilt: -4, body: Sticky },
  { id: "notes", w: 270, h: 240, wide: [0.42, 0.69, 0.02], phone: [0.34, 0.57, 0.04], tilt: 1, body: Notes },
  { id: "chat", w: 300, h: 164, wide: [0.67, 0.74, 0.08], phone: [0.52, 0.84, 0], tilt: -1.5, body: Chat },
];
const N = WINDOWS.length;
const START = 0.03;
const STEP = 0.125;
const FLIGHT = 0.3;
const LAND = 0.92; // share of a flight at which it counts as landed
const spanOf = (i: number) => [START + i * STEP, START + i * STEP + FLIGHT] as const;

type Geo = { W: number; H: number; tx: number; ty: number; phone: boolean };
type Lay = { left: number; top: number; k: number; w: number; h: number; dx: number; dy: number; depth: number; tilt: number };

function layout(g: Geo): Lay[] {
  const s = g.phone ? Math.min(1.1, Math.max(0.6, (g.W / 390) * 0.7, Math.min(g.W / 560, g.H / 1100))) : Math.min(1.4, Math.max(0.7, Math.min(g.W / 1280, g.H / 820)));
  return WINDOWS.map((win) => {
    const [cx, cy, depth] = g.phone ? win.phone : win.wide;
    const k = s * (1 - depth * 0.34);
    const bx = cx * g.W;
    const by = cy * g.H;
    // the top right corner leads, so the window is drawn from there
    const cornerX = bx + (k * win.w) / 2;
    const cornerY = by - (k * win.h) / 2;
    return { left: cornerX - win.w, top: cornerY, k, w: win.w, h: win.h, dx: g.tx - cornerX, dy: g.ty - cornerY, depth, tilt: win.tilt };
  });
}

const ease = (t: number) => t * t * (3 - 2 * t);
const clamp01 = (t: number) => Math.min(1, Math.max(0, t));

/** A window at `a` of its way into the clock: curved path, narrowing and stretching toward it. */
function pose(a: number, L: Lay, px: number, py: number) {
  const t = ease(a);
  const qx = L.dx * 0.6;
  const qy = L.dy * 0.22 + 30;
  const x = 2 * (1 - t) * t * qx + t * t * L.dx + px * (1 - a);
  const y = 2 * (1 - t) * t * qy + t * t * L.dy + py * (1 - a);
  const sx = L.k * (1 - 0.97 * ease(Math.pow(a, 0.85)));
  const sy = L.k * (1 - 0.97 * ease(Math.pow(a, 1.5))) * (1 + 0.32 * Math.sin(Math.PI * a));
  const r = L.tilt * (1 - a) + 9 * Math.sin(Math.PI * a);
  return {
    transform: `translate3d(${x.toFixed(2)}px,${y.toFixed(2)}px,0) rotate(${r.toFixed(2)}deg) scale(${sx.toFixed(4)},${sy.toFixed(4)})`,
    opacity: a < 0.78 ? 1 : 1 - (a - 0.78) / 0.22,
  };
}

function useGeo(stage: React.RefObject<HTMLElement | null>, follow: boolean) {
  const [geo, setGeo] = useState<Geo | null>(null);
  useEffect(() => {
    const el = stage.current;
    const clock = document.querySelector<HTMLElement>("[data-clock]");
    if (!el) return;
    const measure = () => {
      const W = el.clientWidth;
      const H = el.clientHeight;
      const phone = W < 768;
      let tx = W - 40;
      let ty = 18;
      if (follow && clock) {
        const r = clock.getBoundingClientRect();
        tx = r.left + r.width / 2;
        ty = r.top + r.height / 2;
      }
      setGeo((g) => (g && g.W === W && g.H === H && g.tx === tx && g.ty === ty ? g : { W, H, tx, ty, phone }));
    };
    measure();
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    if (clock) ro.observe(clock);
    return () => ro.disconnect();
  }, [stage, follow]);
  return geo;
}

export function Gather() {
  const reduce = useReduced();
  const ref = useRef<HTMLElement>(null);
  // The windows drift and the caret blinks only while this scene is on screen; nothing loops once it is passed.
  const [live, setLive] = useState(false);
  useEffect(() => {
    const el = ref.current;
    if (!el || reduce) return setLive(false);
    const io = new IntersectionObserver(([e]) => setLive(e.isIntersecting && e.intersectionRatio > 0), { threshold: [0, 0.02] });
    io.observe(el);
    return () => io.disconnect();
  }, [reduce]);
  return (
    <section ref={ref} aria-labelledby="gather-title" data-live={live} className="gather relative">
      {reduce ? <Still /> : <Pinned />}
    </section>
  );
}

function Line({ style, still }: { style?: React.ComponentProps<typeof motion.h2>["style"]; still?: boolean }) {
  return (
    <div className={`pointer-events-none absolute inset-0 z-20 flex justify-center px-6 ${still ? "items-end pb-[11svh]" : "items-end pb-[13svh]"}`}>
      <motion.h2 id="gather-title" style={style} className="text-center text-[40px] leading-[1.04] font-semibold tracking-[-0.035em] text-balance text-white sm:text-[clamp(48px,5.6vw,84px)]">
        Six windows. <span className="text-white/60">One clock.</span>
      </motion.h2>
    </div>
  );
}

function Atmosphere({ dim, glow, tx, ty }: { dim?: MotionValue<number>; glow?: MotionValue<number> | number; tx: number; ty: number }) {
  return (
    <div aria-hidden className="absolute inset-0 bg-[#0b1829]">
      <motion.div className="gather-light absolute inset-0" style={dim ? { opacity: dim } : undefined} />
      <motion.div className="gather-clock-glow" style={{ left: tx, top: ty, opacity: glow }} />
      <div className="grain absolute inset-0" />
      <div className="gather-fade absolute inset-0" />
    </div>
  );
}

function Pinned() {
  const ref = useRef<HTMLDivElement>(null);
  const stage = useRef<HTMLDivElement>(null);
  const geo = useGeo(stage, true);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end end"] });
  const p = useSpring(scrollYProgress, { stiffness: 120, damping: 26, mass: 0.5 });

  // pointer parallax, smoothed
  const mxRaw = useMotionValue(0);
  const myRaw = useMotionValue(0);
  const mx = useSpring(mxRaw, { stiffness: 60, damping: 18 });
  const my = useSpring(myRaw, { stiffness: 60, damping: 18 });
  useEffect(() => {
    const move = (e: PointerEvent) => {
      if (e.pointerType !== "mouse") return;
      mxRaw.set((e.clientX / window.innerWidth) * 2 - 1);
      myRaw.set((e.clientY / window.innerHeight) * 2 - 1);
    };
    window.addEventListener("pointermove", move, { passive: true });
    return () => window.removeEventListener("pointermove", move);
  }, [mxRaw, myRaw]);

  // each landing makes the clock breathe once
  const landed = useRef(0);
  useMotionValueEvent(p, "change", (v) => {
    let n = 0;
    for (let i = 0; i < N; i++) {
      const [a, b] = spanOf(i);
      if (v >= a + (b - a) * LAND) n++;
    }
    if (n > landed.current) window.dispatchEvent(new Event(CLOCK_PULSE));
    landed.current = n;
  });

  const lays = useMemo(() => (geo ? layout(geo) : null), [geo]);
  const glow = useTransform(p, (v) => {
    let g = 0;
    for (let i = 0; i < N; i++) {
      const [a, b] = spanOf(i);
      g += ease(clamp01((v - a - (b - a) * 0.7) / ((b - a) * 0.5)));
    }
    // dark until the pin starts, or the glow would draw the section's edge
    return ease(clamp01(v / 0.05)) * 0.25 + (g / N) * 0.75;
  });
  const dim = useTransform(p, [0, START + N * STEP + 0.1], [1, 0.55]);
  const end = START + (N - 1) * STEP + FLIGHT;
  // The line arrives while the last windows are still on their way, so it never stands alone on an empty screen.
  const lineOpacity = useTransform(p, [end - 0.36, end - 0.24], [0, 1]);
  const lineY = useTransform(p, [end - 0.36, end - 0.22], [22, 0]);

  return (
    <div ref={ref} className="relative h-[240vh] md:h-[260vh]">
      <div ref={stage} className="sticky top-0 h-svh overflow-hidden">
        <Atmosphere dim={dim} glow={glow} tx={geo?.tx ?? 0} ty={geo?.ty ?? 0} />
        {lays &&
          WINDOWS.map((win, i) => <Flying key={win.id} spec={win} lay={lays[i]} i={i} p={p} mx={mx} my={my} phone={geo!.phone} />)}
        <Line style={{ opacity: lineOpacity, y: lineY }} />
      </div>
    </div>
  );
}

function Flying({ spec, lay, i, p, mx, my, phone }: { spec: Spec; lay: Lay; i: number; p: MotionValue<number>; mx: MotionValue<number>; my: MotionValue<number>; phone: boolean }) {
  const [a0, a1] = spanOf(i);
  const amp = phone ? 0 : 10 + 26 * (1 - lay.depth);
  const pv = useTransform([p, mx, my], ([v, x, y]: number[]) => pose(clamp01((v - a0) / (a1 - a0)), lay, x * amp, y * amp * 0.6));
  const transform = useTransform(pv, (o) => o.transform);
  const opacity = useTransform(pv, (o) => o.opacity);
  const visibility = useTransform(opacity, (o) => (o <= 0.01 ? "hidden" : "visible"));
  return (
    <motion.div
      aria-hidden
      className="absolute"
      style={{ left: lay.left, top: lay.top, width: lay.w, height: lay.h, transformOrigin: "100% 0", transform, opacity, visibility, zIndex: Math.round((1 - lay.depth) * 10) }}
    >
      <Body spec={spec} depth={lay.depth} i={i} />
    </motion.div>
  );
}

function Body({ spec, depth, i }: { spec: Spec; depth: number; i: number }) {
  const blur = depth * 2.4;
  return (
    <div
      className="win-drift h-full w-full"
      style={{
        animationDuration: `${8 + (i % 3) * 1.7}s`,
        animationDelay: `${-i * 1.9}s`,
        filter: depth > 0.08 ? `blur(${blur.toFixed(1)}px) brightness(${(1 - depth * 0.45).toFixed(2)})` : undefined,
      }}
    >
      {spec.body}
    </div>
  );
}

/** Reduced motion: one still frame of the same story. The windows are caught on their way into the corner, the line sits below them. */
function Still() {
  const stage = useRef<HTMLDivElement>(null);
  const geo = useGeo(stage, false);
  // the windows keep to the upper two thirds so the line has the bottom to itself
  const lays = useMemo(() => (geo ? layout({ ...geo, H: geo.H * 0.68, ty: geo.ty }) : null), [geo]);
  const at = [0.5, 0.36, 0.22, 0.1, 0.04, 0];
  return (
    <div ref={stage} className="relative h-[max(100svh,640px)] overflow-hidden">
      <Atmosphere glow={0.7} tx={geo?.tx ?? 0} ty={geo?.ty ?? 0} />
      {lays &&
        WINDOWS.map((win, i) => {
          const o = pose(at[i], lays[i], 0, 0);
          return (
            <div key={win.id} aria-hidden className="absolute" style={{ left: lays[i].left, top: lays[i].top + (geo?.H ?? 0) * 0.04, width: win.w, height: win.h, transformOrigin: "100% 0", transform: o.transform, opacity: o.opacity, zIndex: Math.round((1 - lays[i].depth) * 10) }}>
              <Body spec={win} depth={lays[i].depth} i={i} />
            </div>
          );
        })}
      <Line still />
    </div>
  );
}
