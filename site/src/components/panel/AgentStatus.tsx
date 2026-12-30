"use client";

import { useEffect, useRef } from "react";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { DOT_STILL, dotMode, dotPattern, type DotMode } from "@/lib/agentDots";

const SIZE = 15;
const DOT = 3.6;
const GAP = (SIZE - DOT * 3) / 2;

/** 3 by 3 dots that move differently for thinking, reading, running and editing. About 30fps, written straight to the DOM. */
export function AgentDots({ mode }: { mode: DotMode }) {
  const reduce = useReducedMotion();
  const dots = useRef<(HTMLSpanElement | null)[]>([]);

  useEffect(() => {
    const paint = (values: number[]) => values.forEach((v, i) => dots.current[i] && (dots.current[i]!.style.opacity = v.toFixed(3)));
    if (reduce) return paint(DOT_STILL);
    const start = performance.now();
    let raf = 0;
    let last = 0;
    const loop = (now: number) => {
      if (now - last >= 33) {
        last = now;
        paint(dotPattern(mode, (now - start) / 1000));
      }
      raf = requestAnimationFrame(loop);
    };
    raf = requestAnimationFrame(loop);
    return () => cancelAnimationFrame(raf);
  }, [mode, reduce]);

  return (
    <span aria-hidden className="grid shrink-0" style={{ width: SIZE, height: SIZE, gridTemplateColumns: `repeat(3, ${DOT}px)`, gap: GAP }}>
      {Array.from({ length: 9 }, (_, i) => (
        <span key={i} className="relative" style={{ width: DOT, height: DOT, borderRadius: 1.2, background: "rgba(255,255,255,.14)" }}>
          <span
            ref={(el) => {
              dots.current[i] = el;
            }}
            className="absolute inset-0"
            style={{ borderRadius: 1.2, background: "#A99CF8", opacity: 0 }}
          />
        </span>
      ))}
    </span>
  );
}

/** Dots plus the live status line: a band of light sweeps the text, and a new status rolls in from below. */
export function AgentStatus({ status }: { status: string }) {
  const reduce = useReducedMotion();
  return (
    <span className="flex items-center gap-2">
      <AgentDots mode={dotMode(status)} />
      {/* old and new status share one grid cell, so they cross in place */}
      <span className="inline-grid">
        {reduce ? (
          <span className="text-white/90">{status}</span>
        ) : (
          <AnimatePresence initial={false}>
            <motion.span
              key={status}
              className="agent-sweep whitespace-nowrap [grid-area:1/1]"
              initial={{ opacity: 0, y: 7, filter: "blur(2px)" }}
              animate={{ opacity: 1, y: 0, filter: "blur(0px)" }}
              exit={{ opacity: 0, y: -7, filter: "blur(2px)" }}
              transition={{ duration: 0.22, ease: [0.22, 1, 0.36, 1] }}
            >
              {status}
            </motion.span>
          </AnimatePresence>
        )}
      </span>
    </span>
  );
}
