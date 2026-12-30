"use client";

import { useRef } from "react";
import { motion, useScroll, useSpring, useTransform } from "motion/react";
import { site } from "@/config";
import { useReduced } from "@/lib/useReduced";
import { Footer } from "./Footer";
import { IGitHub } from "./panel/icons";

/** The page ends on a lit screen that faces up. It opens as you reach the bottom, and its light climbs to the words. */
export function Finale() {
  const ref = useRef<HTMLElement>(null);
  const reduce = useReduced();
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start 0.75", "end end"] });
  const p = useSpring(scrollYProgress, { stiffness: 140, damping: 30, mass: 0.6 });
  const open = useTransform(p, [0.1, 1], [0.05, 1]);
  const light = useTransform(p, [0.1, 0.9], [0, 1]);
  const climb = useTransform(p, [0.1, 1], [0.55, 1]);
  const words = useTransform(p, [0.35, 0.95], [0.25, 1]);
  const rise = useTransform(p, [0.35, 1], [26, 0]);

  return (
    <section ref={ref} aria-labelledby="finale-title" className="finale relative flex min-h-[100svh] flex-col overflow-hidden bg-ink pt-[16svh]">
      <motion.div style={reduce ? undefined : { opacity: words, y: rise }} className="relative z-10 flex flex-col items-center px-5 text-center">
        <h2 id="finale-title" className="finale-title text-[44px] leading-[1.04] font-semibold tracking-[-0.035em] sm:text-[76px]">
          Click the clock.
          <br />
          See your day.
        </h2>
        <a
          href={site.primary.href}
          target="_blank"
          rel="noopener noreferrer"
          className="mt-10 flex h-12 items-center gap-2 rounded-full bg-white px-6 text-[15px] font-semibold text-[#0a0f16] transition-transform hover:scale-[1.02] active:scale-[.98]"
        >
          <IGitHub size={17} /> {site.primary.label}
        </a>
        <p className="mt-4 text-[13.5px] text-white/60">Free and open source. macOS 14 or later.</p>
      </motion.div>

      <div className="relative mt-auto pt-24" aria-hidden>
        <motion.div className="finale-light" style={reduce ? undefined : { opacity: light, scaleY: climb }}>
          <span className="finale-beam finale-beam-l" />
          <span className="finale-beam finale-beam-r" />
          <span className="finale-haze" />
          <span className="finale-spill" />
        </motion.div>
        <div className="finale-stage">
          <motion.div className="finale-screen" style={reduce ? undefined : { scaleY: open }}>
            <span className="finale-colour" />
          </motion.div>
          <div className="finale-lip" />
        </div>
      </div>
      <div aria-hidden className="grain absolute inset-0" />
      <Footer />
    </section>
  );
}
