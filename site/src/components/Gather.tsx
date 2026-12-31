"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { motion, useMotionValue, useMotionValueEvent, useScroll, useSpring, useTransform, type MotionValue } from "motion/react";
import { useReduced } from "@/lib/useReduced";
import { useDesktop } from "./Desktop";
import { CLOCK_PULSE } from "./MenuBar";
import { Panel } from "./panel/Panel";

/**
 * Everything goes into the clock. Six windows lie around the line; scrolling pulls them, one after another,
 * into the menu bar clock. As the last one goes in, the panel opens from it.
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
          <span className="w-4 -translate-y-[6px] text-right text-[10px] text-white/45 tabular-nums">{h}</span>
        </div>
      ))}
      <div className="absolute top-[37px] right-4 left-10 h-[22px] rounded-[5px] bg-[#9b8cf0]/25 px-2 py-[2.5px] text-[11.5px] leading-[17px] font-medium text-[#d6cffd] shadow-[inset_2px_0_#9b8cf0]">Design review</div>
      <div className="absolute top-[121px] right-4 left-10 h-[22px] rounded-[5px] bg-[#5a9cf0]/22 px-2 py-[2.5px] text-[11.5px] leading-[17px] font-medium text-[#cfe2ff] shadow-[inset_2px_0_#5a9cf0]">Call with Halo</div>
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
    <div className="px-5 pt-1.5 text-[13px]">
      <p className="text-[16px] font-semibold tracking-[-0.01em] text-white">Northwind website</p>
      <p className="mt-0.5 text-[11px] text-white/50">Edited Tuesday</p>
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
    <div className="space-y-[5px] px-4 pt-1.5 font-mono text-[11px] leading-[1.5] text-white/80">
      <p><span className="text-white/40">~ %</span> quota</p>
      <p className="flex items-center gap-2.5"><span className="w-[124px] truncate">alex@northwind.co</span><Bar v={88} /><span className="tabular-nums">88%</span><span className="text-white/40">3h 24m</span></p>
      <p className="flex items-center gap-2.5"><span className="w-[124px] truncate">studio@halo.dev</span><Bar v={80} /><span className="tabular-nums">80%</span><span className="text-white/40">1h 36m</span></p>
      <p><span className="text-white/40">~ %</span> <span className="win-caret" /></p>
    </div>
  </Chrome>
);

const Reminder = ({ children, due }: { children: string; due: string }) => (
  <li className="flex items-center gap-2.5 border-b border-white/[.06] py-[7px] last:border-0">
    <span className="size-[13px] shrink-0 rounded-full shadow-[inset_0_0_0_1.2px_rgba(255,255,255,.35)]" />
    <span className="flex-1 truncate text-white/85">{children}</span>
    <span className="text-[11px] text-white/50">{due}</span>
  </li>
);

const Reminders = (
  <Chrome title="Reminders">
    <div className="px-4 pt-1 text-[12.5px]">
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
    <p className="win-hand text-[20px] leading-[1.25] text-white/90">Logo for Halo</p>
    <p className="win-hand mt-1 text-[15px] text-white/60">some day...</p>
  </div>
);

const Chat = (
  <Chrome title="halo-shop">
    <div className="flex flex-col gap-2 px-3.5 pt-1.5 text-[12.5px] leading-[1.4]">
      <p className="max-w-[78%] self-end rounded-[12px] rounded-br-[4px] bg-white/[.12] px-2.5 py-1.5 text-white/90">Make the cart button bigger</p>
      <p className="max-w-[82%] rounded-[12px] rounded-bl-[4px] bg-white/[.06] px-2.5 py-1.5 text-white/80">I need to edit cart.tsx. Allow?</p>
      <p className="mt-0.5 flex items-center gap-1.5 text-[12px] text-white/65">
        <span className="win-wait" />
        Waiting for you
      </p>
    </div>
  </Chrome>
);

// The order is the order they fly; the agent that waits for you goes last. On a phone they lie in a pile, first on top.
const WINDOWS: Spec[] = [
  { id: "reminders", w: 262, h: 184, wide: [0.852, 0.265, 0.1], phone: [0.6, 0.17, 0], tilt: 1.5, body: Reminders },
  { id: "calendar", w: 262, h: 236, wide: [0.6, 0.31, 0.06], phone: [0.38, 0.385, 0], tilt: -1.5, body: Calendar },
  { id: "terminal", w: 392, h: 132, wide: [0.235, 0.19, 0.12], phone: [0.5, 0.605, 0.3], tilt: -1, body: Terminal },
  { id: "notes", w: 270, h: 224, wide: [0.795, 0.715, 0], phone: [0.63, 0.42, 0.12], tilt: 1.2, body: Notes },
  { id: "sticky", w: 176, h: 128, wide: [0.125, 0.8, 0.12], phone: [0.25, 0.15, 0.1], tilt: -4, body: Sticky },
  { id: "chat", w: 306, h: 164, wide: [0.44, 0.8, 0], phone: [0.47, 0.6, 0], tilt: -1.5, body: Chat },
];
const N = WINDOWS.length;
const START = 0.04;
const STEP = 0.085;
const FLIGHT = 0.22;
const LAND = 0.92; // share of a flight at which it counts as landed
const spanOf = (i: number) => [START + i * STEP, START + i * STEP + FLIGHT] as const;
/** The panel opens as the last window goes in. */
const OPEN = START + (N - 1) * STEP + FLIGHT * 0.8;

type Geo = { W: number; H: number; tx: number; ty: number; phone: boolean };
type Lay = { left: number; top: number; k: number; w: number; h: number; dx: number; dy: number; depth: number; tilt: number };

/** Every window is laid out at its real size, so its text is sharp and only ever shrinks. */
function layout(g: Geo): Lay[] {
  const s = g.phone ? Math.min(1.5, Math.max(0.8, Math.min(g.W / 390, g.H / 760))) : Math.min(2, Math.max(0.8, Math.min(g.W / 1060, g.H / 650)));
  return WINDOWS.map((win) => {
    const [cx, cy, depth] = g.phone ? win.phone : win.wide;
    const k = s * (1 - depth * 0.34);
    const w = k * win.w;
    const h = k * win.h;
    // the top right corner leads, so the window is drawn from there
    const cornerX = cx * g.W + w / 2;
    const cornerY = cy * g.H - h / 2;
    return { left: cornerX - w, top: cornerY, k, w, h, dx: g.tx - cornerX, dy: g.ty - cornerY, depth, tilt: win.tilt };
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
  const sx = (1 - 0.97 * ease(Math.pow(a, 0.85)));
  const sy = (1 - 0.97 * ease(Math.pow(a, 1.5))) * (1 + 0.32 * Math.sin(Math.PI * a));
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

/** The line stands at the left, where the hero has its own, so it is there from the first window to the open panel. */
function Line({ after }: { after?: boolean }) {
  return (
    <div className="gather-line">
      <h2 id="gather-title" className="text-[40px] leading-[1.04] font-semibold tracking-[-0.035em] text-white sm:text-[clamp(48px,5.6vw,84px)]">
        <span className="block">Six windows.</span> <span className="block text-white/60">One clock.</span>
      </h2>
      <p data-on={after} className="gather-after text-[16px] leading-[1.55] text-white/80 sm:text-[19px]">
        Your day, tasks, agents and AI limits, in one panel.
      </p>
    </div>
  );
}

function Atmosphere({ glow, tx, ty }: { glow?: MotionValue<number> | number; tx: number; ty: number }) {
  return (
    <div aria-hidden className="absolute inset-0">
      <div className="gather-light absolute inset-0" />
      <motion.div className="gather-clock-glow" style={{ left: tx, top: ty, opacity: glow }} />
      <div className="grain absolute inset-0" />
      <div className="gather-fade absolute inset-0" />
    </div>
  );
}

/** The real panel, hanging from the clock. It gives way when the visitor opens the one in the menu bar. */
function Opened({ on }: { on: boolean }) {
  const { open } = useDesktop();
  const show = on && !open;
  return (
    <div className="gather-panel" data-on={show} inert={!show}>
      <Panel className="h-full" />
    </div>
  );
}

function Pinned() {
  const ref = useRef<HTMLDivElement>(null);
  const stage = useRef<HTMLDivElement>(null);
  const geo = useGeo(stage, true);
  const [opened, setOpened] = useState(false);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end end"] });
  const p = useSpring(scrollYProgress, { stiffness: 260, damping: 36, mass: 0.4 });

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
    setOpened(v >= OPEN);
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

  return (
    <div ref={ref} className="relative h-[185vh]">
      <div ref={stage} className="sticky top-0 h-svh min-h-[560px] overflow-hidden">
        <Atmosphere glow={glow} tx={geo?.tx ?? 0} ty={geo?.ty ?? 0} />
        <Line after={opened} />
        {lays &&
          WINDOWS.map((win, i) => <Flying key={win.id} spec={win} lay={lays[i]} i={i} p={p} mx={mx} my={my} phone={geo!.phone} />)}
        <Opened on={opened} />
      </div>
    </div>
  );
}

function Flying({ spec, lay, i, p, mx, my, phone }: { spec: Spec; lay: Lay; i: number; p: MotionValue<number>; mx: MotionValue<number>; my: MotionValue<number>; phone: boolean }) {
  const [a0, a1] = spanOf(i);
  const amp = phone ? 0 : 6 + 60 * lay.depth;
  const pv = useTransform([p, mx, my], ([v, x, y]: number[]) => pose(clamp01((v - a0) / (a1 - a0)), lay, x * amp, y * amp * 0.6));
  const transform = useTransform(pv, (o) => o.transform);
  const opacity = useTransform(pv, (o) => o.opacity);
  const visibility = useTransform(opacity, (o) => (o <= 0.01 ? "hidden" : "visible"));
  return (
    <motion.div aria-hidden className="absolute" style={{ left: lay.left, top: lay.top, width: lay.w, height: lay.h, transformOrigin: "100% 0", transform, opacity, visibility, zIndex: 20 - i }}>
      <Body spec={spec} lay={lay} i={i} />
    </motion.div>
  );
}

function Body({ spec, lay, i }: { spec: Spec; lay: Lay; i: number }) {
  return (
    <div className="win-drift h-full w-full" style={{ animationDuration: `${8 + (i % 3) * 1.7}s`, animationDelay: `${-i * 1.9}s` }}>
      <div style={{ width: spec.w, height: spec.h, zoom: lay.k }}>{spec.body}</div>
    </div>
  );
}

/** Reduced motion: the end of the same story. The line, and the panel under the clock. */
function Still() {
  return (
    <div className="relative h-[max(100svh,640px)] overflow-hidden">
      <Atmosphere tx={0} ty={0} glow={0} />
      <Line after />
      <Opened on />
    </div>
  );
}
