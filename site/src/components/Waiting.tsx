"use client";

import { useEffect, useRef, useState } from "react";
import { useReduced } from "@/lib/useReduced";

/** Glass keys in the dark, one per running agent. Only the one that waits for you gives light, and every rim near it catches some. */
const KEYS: { icon: string; name: string; reason: string }[] = [
  { icon: "M5 7l3.4 3L5 13M10.5 13.5H15", name: "dotfiles", reason: "needs permission" },
  { icon: "M7.4 6L3.8 10l3.6 4M12.6 6l3.6 4-3.6 4", name: "northwind-web", reason: "needs your answer" },
  { icon: "M3 6.4c0-.8.6-1.4 1.4-1.4h3.4l1.7 1.8h6.1c.8 0 1.4.6 1.4 1.4v5.6c0 .8-.6 1.4-1.4 1.4H4.4c-.8 0-1.4-.6-1.4-1.4z", name: "halo-brand", reason: "needs your answer" },
  { icon: "M5 7l3.4 3L5 13M10.5 13.5H15", name: "halo-shop", reason: "needs permission" },
  { icon: "M6.5 5.5a1.7 1.7 0 1 0 0 .01M6.5 7.2v5.6M6.5 14.5a1.7 1.7 0 1 0 0 .01M13.5 7.2a1.7 1.7 0 1 0 0-.01M13.5 7.2c0 3-3.4 3.2-6.6 4.4", name: "margin", reason: "needs your answer" },
  { icon: "M4 5.2h12v9.6H4zM4 8.2h12M6 6.7h.01M8 6.7h.01", name: "brand-kit", reason: "needs permission" },
  { icon: "M7.4 6L3.8 10l3.6 4M12.6 6l3.6 4-3.6 4", name: "cart-api", reason: "needs permission" },
];
const ORDER = [3, 1, 5];
/** One agent asks, gets its click, and the next one asks. */
const STAY = 1600;

export function Waiting() {
  const reduce = useReduced();
  const ref = useRef<HTMLElement>(null);
  const [turn, setTurn] = useState(0);
  /** The key under the pointer answers at once and holds the light. */
  const [over, setOver] = useState<number | null>(null);
  const [phase, setPhase] = useState<"lit" | "press" | "off">("lit");

  useEffect(() => {
    if (reduce) {
      setTurn(0);
      setPhase("lit");
      return;
    }
    let timers: number[] = [];
    const stop = () => {
      timers.forEach(clearTimeout);
      timers = [];
    };
    const round = (first: boolean) => {
      stop();
      if (!first) setTurn((t) => (t + 1) % ORDER.length);
      timers = [
        window.setTimeout(() => setPhase("lit"), first ? 60 : 180),
        window.setTimeout(() => setPhase("press"), STAY - 420),
        window.setTimeout(() => setPhase("off"), STAY - 180),
        window.setTimeout(() => round(false), STAY),
      ];
    };
    const io = new IntersectionObserver(([e]) => {
      stop();
      if (e.isIntersecting) round(true);
      else setPhase("off");
    }, { threshold: 0.2 });
    if (ref.current) io.observe(ref.current);
    return () => {
      stop();
      io.disconnect();
    };
  }, [reduce]);

  const lit = over ?? ORDER[turn];
  const on = over !== null || phase !== "off";
  const key = KEYS[lit];

  return (
    <section ref={ref} id="waiting" aria-labelledby="waiting-title" className="relative scroll-mt-0 flex min-h-svh flex-col justify-center overflow-hidden bg-ink pt-[calc(var(--menubar-h)+24px)] pb-10">
      <div className="keys" data-on={on} data-over={over !== null} style={{ "--lit": lit } as React.CSSProperties} aria-hidden>
        <div className="keys-row" onPointerLeave={() => setOver(null)}>
        <div className="keys-bloom" />
        {KEYS.map((k, i) => (
          <div key={i} className="key" onPointerEnter={(e) => e.pointerType === "mouse" && setOver(i)} data-lit={i === lit} data-press={over === null && i === lit && phase === "press"} style={{ "--i": i, "--icon": icon(k.icon) } as React.CSSProperties}>
            <span className="key-face" />
            <span className="key-rim" />
            <span className="key-icon" />
          </div>
        ))}
        <div className="keys-tag">
          <span className="font-medium text-white">{key.name}</span> <span className="text-white/60">{key.reason}</span>
        </div>
        <svg className="keys-cursor" data-press={phase === "press"} width="26" height="34" viewBox="0 0 26 34">
          <path d="M2 1.6v24.2l5.9-5.5 3.7 8.9 4.6-1.9-3.7-8.8h8.2z" fill="#0b0c0e" stroke="#fff" strokeWidth="1.8" strokeLinejoin="round" />
        </svg>
        </div>
      </div>
      <div className="relative mx-auto mt-14 max-w-[760px] px-5 text-center">
        <h2 id="waiting-title" className="text-balance text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px]">
          Many agents. <span className="text-white/55">The one that needs you lights up.</span>
        </h2>
        <p className="mx-auto mt-5 max-w-[470px] text-balance text-[16px] leading-[1.6] text-white/70">
          When Claude Code stops to ask, one click takes you there.
        </p>
      </div>
    </section>
  );
}

const icon = (d: string) =>
  `url("data:image/svg+xml,${encodeURIComponent(`<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 20 20' fill='none' stroke='#000' stroke-width='1.5' stroke-linecap='round' stroke-linejoin='round'><path d='${d}'/></svg>`)}")`;
