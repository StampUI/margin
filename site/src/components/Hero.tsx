"use client";

import { useEffect, useRef } from "react";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { site } from "@/config";
import { useDesktop } from "./Desktop";
import { Shader, sceneFallback } from "./Shader";
import { Panel } from "./panel/Panel";
import { IClose, IDownload } from "./panel/icons";

export function Hero() {
  const { tryIt, setHeroInView, setOpen } = useDesktop();
  const ref = useRef<HTMLElement>(null);

  // The clock drives the hero panel only while most of the hero is on screen.
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const io = new IntersectionObserver(([e]) => setHeroInView(e.intersectionRatio >= 0.45), { threshold: [0, 0.2, 0.45, 0.7, 1] });
    io.observe(el);
    return () => io.disconnect();
  }, [setHeroInView]);

  return (
    <section ref={ref} id="top" className="relative isolate flex min-h-[max(100svh,720px)] flex-col overflow-hidden">
      <div aria-hidden className="absolute inset-0 -z-10" style={{ background: sceneFallback }} />
      <Shader className="absolute inset-0 -z-10" />
      <div aria-hidden className="grain grain-strong absolute inset-0 -z-10" />
      <div aria-hidden className="hero-melt absolute inset-x-0 bottom-0 -z-10" />

      <div className="relative mx-auto flex w-full max-w-[1100px] flex-1 flex-col items-center px-5 pt-[calc(var(--menubar-h)+15vh)] pb-16 text-center sm:pt-[calc(var(--menubar-h)+17vh)] lg:mx-0 lg:max-w-none lg:items-start lg:justify-center lg:pt-[var(--menubar-h)] lg:pr-[460px] lg:pb-0 lg:pl-[max(56px,7vw)] lg:text-left 3xl:pr-[520px] 3xl:pl-[8vw]">
        <h1 className="text-[44px] leading-[1.02] font-semibold tracking-[-0.035em] text-balance text-white sm:text-[68px] lg:text-[clamp(60px,6.4vw,140px)] 3xl:text-[7vw] lg:leading-[1]">
          Click the clock.
          <br />
          <span className="text-white/65">See your day.</span>
        </h1>
        <p className="mt-6 max-w-[540px] text-[17px] leading-[1.5] text-pretty text-white/90 sm:text-[19px] lg:max-w-[500px] 3xl:mt-8 3xl:max-w-[640px] 3xl:text-[23px]">
          Margin for Mac opens a glass panel from the menu bar clock with your tasks, calendar, AI quota and week. The big things stop slipping.
        </p>
        <div className="mt-9 flex flex-col items-stretch gap-3 sm:flex-row sm:items-center 3xl:mt-11">
          <a
            href={site.primary.href}
            {...(site.primary.external ? { target: "_blank", rel: "noopener noreferrer" } : {})}
            className="flex h-11 items-center justify-center gap-2 rounded-full bg-white px-5 3xl:h-12 3xl:px-6 3xl:text-[15.5px] text-[14.5px] font-semibold text-[#0a0f16] shadow-[0_8px_30px_-8px_rgba(0,0,0,.5)] transition-transform hover:scale-[1.02] active:scale-[.98]"
          >
            <IDownload size={16} />
            {site.primary.label}
          </a>
          <button
            type="button"
            onClick={tryIt}
            className="frost flex h-11 items-center justify-center gap-2 rounded-full px-5 3xl:h-12 3xl:px-6 3xl:text-[15.5px] text-[14.5px] font-semibold text-white transition-transform hover:scale-[1.02] active:scale-[.98]"
          >
            Try it here
            <kbd className="hidden rounded-[5px] bg-white/15 px-1.5 py-px font-sans text-[11px] font-medium text-white/90 sm:inline">⌥⇧Space</kbd>
          </button>
        </div>
        <p className="mt-5 text-[13.5px] text-white/70 3xl:text-[14.5px]">Free and open source. macOS 14 or later. <a href={site.repo} target="_blank" rel="noopener noreferrer" className="underline decoration-white/30 underline-offset-4 hover:text-white">See the code</a> or <a href="#film" className="underline decoration-white/30 underline-offset-4 hover:text-white">watch the film</a></p>

        <Peek onOpen={() => setOpen(true)} />
      </div>

      <HeroPanel />
    </section>
  );
}

/** Wide screens: the real panel slides in from the right edge under the clock. Non-modal, it never takes focus by itself. */
function HeroPanel() {
  const { hero, heroMode, setHero, wide, heroFocus } = useDesktop();
  const reduce = useReducedMotion();
  const ref = useRef<HTMLElement>(null);

  useEffect(() => {
    if (!heroFocus || !hero) return;
    const id = requestAnimationFrame(() => ref.current?.querySelector<HTMLInputElement>("input")?.focus({ preventScroll: true }));
    return () => cancelAnimationFrame(id);
  }, [heroFocus, hero]);

  if (!wide) return null;
  return (
    <AnimatePresence>
      {hero && (
        <motion.aside
          key="hero-panel"
          ref={ref}
          aria-label="Margin panel"
          initial={reduce ? false : { x: "108%" }}
          animate={{ x: 0, opacity: 1 }}
          exit={reduce ? { opacity: 0 } : { x: "108%" }}
          transition={reduce ? { duration: 0.15 } : { type: "spring", stiffness: 190, damping: 28 }}
          className="absolute right-0 z-20 flex w-[380px] flex-col"
          style={{ top: "calc(var(--menubar-h) + 4px)", bottom: 10 }}
        >
          <Panel arrive={!reduce} className="h-full" />
          <button
            type="button"
            onClick={() => setHero(false)}
            aria-label="Close panel"
            tabIndex={heroMode ? 0 : -1}
            className="absolute top-2.5 right-3 grid size-7 place-items-center rounded-full text-white/60 hover:bg-white/10 hover:text-white"
          >
            <IClose size={13} />
          </button>
        </motion.aside>
      )}
    </AnimatePresence>
  );
}

/** Smaller screens: the top of the panel under the buttons, fading out. Tap to open the full one. */
function Peek({ onOpen }: { onOpen: () => void }) {
  return (
    <div className="relative mt-14 h-[380px] w-full max-w-[380px] sm:mt-16 lg:hidden">
      <div
        inert
        aria-hidden
        className="h-[560px] overflow-hidden text-left [mask-image:linear-gradient(180deg,#000_42%,transparent_68%)]"
      >
        <Panel className="h-full rounded-[24px]" />
      </div>
      <button type="button" onClick={onOpen} aria-label="Open the Margin panel" className="absolute inset-0 rounded-[24px]">
        <span className="frost absolute bottom-6 left-1/2 -translate-x-1/2 rounded-full px-3.5 py-1.5 text-[12.5px] font-medium whitespace-nowrap text-white">
          Tap to open
        </span>
      </button>
    </div>
  );
}
