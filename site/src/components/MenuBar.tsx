"use client";

import { useEffect, useRef, useState } from "react";
import { useDesktop } from "./Desktop";

function useClock() {
  const [now, setNow] = useState<Date | null>(null);
  useEffect(() => {
    setNow(new Date());
    const id = setInterval(() => setNow(new Date()), 1000);
    return () => clearInterval(id);
  }, []);
  return now;
}

const Mark = () => (
  <svg width="15" height="15" viewBox="0 0 64 64" aria-hidden>
    <rect x="3" y="3" width="58" height="58" rx="14" fill="none" stroke="currentColor" strokeWidth="5" />
    <rect x="36" y="13" width="15" height="38" rx="5" fill="currentColor" />
  </svg>
);

const StatusIcons = () => (
  <span className="hidden items-center gap-[14px] text-white/90 sm:flex" aria-hidden>
    {/* battery */}
    <svg width="23" height="11" viewBox="0 0 23 11">
      <rect x=".5" y=".5" width="19" height="10" rx="2.8" fill="none" stroke="currentColor" strokeOpacity=".5" />
      <rect x="2" y="2" width="13" height="7" rx="1.6" fill="currentColor" />
      <path d="M21 3.8v3.4c.7-.2 1.2-.9 1.2-1.7s-.5-1.5-1.2-1.7z" fill="currentColor" fillOpacity=".5" />
    </svg>
    {/* wifi */}
    <svg width="15" height="11" viewBox="0 0 15 11" fill="currentColor">
      <path d="M7.5 2.2c2.1 0 4 .8 5.5 2.1l1.1-1.1A9.4 9.4 0 007.5.6 9.4 9.4 0 00.9 3.2L2 4.3a7.9 7.9 0 015.5-2.1z" />
      <path d="M7.5 5.2c1.3 0 2.4.5 3.3 1.2l1.1-1.1a6.3 6.3 0 00-8.8 0l1.1 1.1c.9-.7 2-1.2 3.3-1.2z" />
      <path d="M7.5 8.1c.5 0 .9.2 1.2.4L7.5 9.8 6.3 8.5c.3-.2.7-.4 1.2-.4z" />
    </svg>
    {/* search */}
    <svg width="13" height="13" viewBox="0 0 13 13" fill="none" stroke="currentColor" strokeWidth="1.5">
      <circle cx="5.5" cy="5.5" r="4.2" />
      <path d="M8.6 8.6L12 12" strokeLinecap="round" />
    </svg>
    {/* control centre */}
    <svg width="15" height="13" viewBox="0 0 15 13" fill="none" stroke="currentColor" strokeWidth="1.3">
      <rect x=".7" y=".7" width="13.6" height="4.6" rx="2.3" />
      <rect x=".7" y="7.7" width="13.6" height="4.6" rx="2.3" />
      <circle cx="11.9" cy="3" r="1.3" fill="currentColor" />
      <circle cx="3.1" cy="10" r="1.3" fill="currentColor" />
    </svg>
  </span>
);

const NAV = [
  { href: "#tour", label: "Tour" },
  { href: "#resurfacing", label: "Resurfacing" },
  { href: "#private", label: "Privacy" },
  { href: "#source", label: "Source" },
];

export function MenuBar() {
  const { open, toggle, setOpen, seen, clockRef } = useDesktop();
  const now = useClock();
  const hoverTimer = useRef<number | null>(null);

  const day = now ? now.toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric" }).replace(",", "") : "Thu Dec 31";
  const time = now ? now.toLocaleTimeString("en-US", { hour: "numeric", minute: "2-digit" }) : "9:41 AM";

  const onEnter = (e: React.PointerEvent) => {
    if (e.pointerType !== "mouse" || open) return;
    hoverTimer.current = window.setTimeout(() => setOpen(true), 450);
  };
  const onLeave = () => {
    if (hoverTimer.current) clearTimeout(hoverTimer.current);
  };

  return (
    <header
      className="fixed inset-x-0 top-0 z-[60] flex h-[var(--menubar-h)] items-center justify-between border-b border-white/[.06] bg-[rgba(12,22,36,.32)] pr-1.5 pl-3 text-[13px] font-medium text-white backdrop-blur-xl backdrop-saturate-150 sm:pl-4"
    >
      <nav aria-label="Site" className="flex min-w-0 items-center gap-0.5">
        <a href="#top" className="flex items-center gap-2 rounded-[5px] px-1.5 py-[3px] font-semibold hover:bg-white/15">
          <Mark />
          <span>Margin</span>
        </a>
        {NAV.map((n) => (
          <a key={n.href} href={n.href} className="hidden rounded-[5px] px-2 py-[3px] font-normal text-white/90 hover:bg-white/15 md:block">
            {n.label}
          </a>
        ))}
      </nav>
      <div className="flex items-center gap-3">
        <StatusIcons />
        <div className="relative">
          <button
            ref={clockRef}
            type="button"
            onClick={toggle}
            onPointerEnter={onEnter}
            onPointerLeave={onLeave}
            aria-expanded={open}
            aria-haspopup="dialog"
            aria-label={`${day}, ${time}. ${open ? "Close" : "Open"} the Margin panel`}
            className={`relative rounded-[5px] px-2 py-[3px] whitespace-nowrap tabular-nums transition-colors ${open ? "bg-white/20" : "hover:bg-white/15"}`}
          >
            {!seen && (
              <span aria-hidden className="pointer-events-none absolute inset-0 rounded-[6px] ring-1 ring-white/60" style={{ animation: "ring-pulse 2.4s cubic-bezier(.22,1,.36,1) infinite" }} />
            )}
            <span className="hidden sm:inline">{day}&nbsp;&nbsp;</span>
            {time}
          </button>
          <ClockHint hidden={seen} />
        </div>
      </div>
    </header>
  );
}

function ClockHint({ hidden }: { hidden: boolean }) {
  return (
    <div
      aria-hidden
      className="pointer-events-none absolute top-[calc(100%+12px)] right-1 flex flex-col items-end transition-opacity duration-500"
      style={{ opacity: hidden ? 0 : 1 }}
    >
      <svg width="10" height="6" viewBox="0 0 10 6" className="mr-5 -mb-px">
        <path d="M0 6L5 0l5 6" fill="rgba(255,255,255,.18)" />
      </svg>
      <span className="frost rounded-full px-3 py-1 text-[12px] font-medium whitespace-nowrap text-white">Click the clock</span>
    </div>
  );
}
