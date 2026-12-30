"use client";

import { useEffect, useState } from "react";
import { site } from "@/config";
import { useDesktop } from "./Desktop";
import { Shader, sceneFallback } from "./Shader";
import { IGitHub } from "./panel/icons";

function useDays() {
  const [days, setDays] = useState<[string, string][]>([
    ["Wed", "Dec 30"],
    ["Thu", "Dec 31"],
    ["Fri", "Jan 1"],
  ]);
  useEffect(() => {
    const out: [string, string][] = [-1, 0, 1].map((o) => {
      const d = new Date();
      d.setDate(d.getDate() + o);
      return [d.toLocaleDateString("en-US", { weekday: "short" }), d.toLocaleDateString("en-US", { month: "short", day: "numeric" })];
    });
    setDays(out);
  }, []);
  return days;
}

export function Hero() {
  const { setOpen } = useDesktop();
  const days = useDays();

  return (
    <section id="top" className="relative isolate flex min-h-[max(100svh,720px)] flex-col overflow-hidden">
      <div aria-hidden className="absolute inset-0 -z-10" style={{ background: sceneFallback }} />
      <Shader className="absolute inset-0 -z-10" />
      <div aria-hidden className="grain grain-strong absolute inset-0 -z-10" />

      <div className="relative mx-auto flex w-full max-w-[1100px] flex-1 flex-col items-center px-5 pt-[calc(var(--menubar-h)+15vh)] text-center sm:pt-[calc(var(--menubar-h)+17vh)]">
        <p className="frost mb-7 inline-flex items-center gap-2 rounded-full px-3 py-1 text-[12.5px] font-medium text-white">
          <span className="size-1.5 rounded-full bg-[#9cd0ff]" aria-hidden />
          Free and open source, for macOS
        </p>
        <h1 className="text-[44px] leading-[1.02] font-semibold tracking-[-0.035em] text-balance text-white sm:text-[68px] lg:text-[84px]">
          Click the clock.
          <br />
          <span className="text-white/65">See your day.</span>
        </h1>
        <p className="mt-6 max-w-[540px] text-[17px] leading-[1.5] text-pretty text-white/90 sm:text-[19px]">
          Margin opens a glass panel from the menu bar clock with your tasks, calendar, AI quota and week. The big things stop slipping.
        </p>
        <div className="mt-9 flex flex-col items-center gap-3 sm:flex-row">
          <a
            href={site.primary.href}
            {...(site.primary.external ? { target: "_blank", rel: "noopener noreferrer" } : {})}
            className="flex h-11 items-center gap-2 rounded-full bg-white px-5 text-[14.5px] font-semibold text-[#0a0f16] shadow-[0_8px_30px_-8px_rgba(0,0,0,.5)] transition-transform hover:scale-[1.02] active:scale-[.98]"
          >
            <IGitHub size={16} />
            {site.primary.label}
          </a>
          <button
            type="button"
            onClick={() => setOpen(true)}
            className="frost flex h-11 items-center gap-2 rounded-full px-5 text-[14.5px] font-semibold text-white transition-transform hover:scale-[1.02] active:scale-[.98]"
          >
            Try it here
            <kbd className="hidden rounded-[5px] bg-white/15 px-1.5 py-px font-sans text-[11px] font-medium text-white/90 sm:inline">⌥⇧Space</kbd>
          </button>
        </div>
      </div>

      <DateStrip days={days} />
    </section>
  );
}

function DateStrip({ days }: { days: [string, string][] }) {
  return (
    <div aria-hidden className="relative mt-16 h-[300px] w-full sm:h-[340px]">
      {/* hairline frame grid, fading out toward the dark */}
      <div className="absolute inset-0 [mask-image:linear-gradient(180deg,transparent,#000_18%,#000_55%,transparent)]">
        <div className="absolute inset-x-0 top-[78px] h-px bg-white/15" />
        <div className="absolute inset-x-0 top-[210px] h-px bg-white/10" />
        <div className="absolute inset-y-0 left-1/3 hidden w-px bg-white/12 md:block" />
        <div className="absolute inset-y-0 left-2/3 hidden w-px bg-white/12 md:block" />
        {[33.333, 66.666].map((x) =>
          [78, 210].map((y) => (
            <span key={`${x}-${y}`} className="absolute hidden size-[5px] -translate-x-1/2 -translate-y-1/2 bg-white/50 md:block" style={{ left: `${x}%`, top: y }} />
          )),
        )}
      </div>
      <div className="relative grid h-full grid-cols-1 md:grid-cols-3">
        {days.map(([d, date], i) => (
          <div key={i} className={`flex flex-col items-center ${i !== 1 ? "hidden md:flex" : ""}`} style={{ opacity: i === 1 ? 1 : 0.55 }}>
            <p className="pt-6 text-[26px] font-semibold tracking-[-0.02em] sm:text-[30px]">
              <span className="text-white">{d}</span> <span className="text-white/55">{date}</span>
            </p>
            {i === 1 && (
              <div className="frost mt-10 w-[min(300px,82vw)] overflow-hidden rounded-[18px] text-left">
                <p className="border-b border-white/15 bg-white/10 px-4 py-2 text-[12.5px] font-medium text-white/90">Next</p>
                <div className="px-4 py-3">
                  <p className="text-[17px] font-medium text-white">Design review</p>
                  <p className="text-[14px] text-white/70">10:30 to 11:00</p>
                </div>
              </div>
            )}
            {i === 0 && (
              <div className="frost mt-10 flex items-center gap-2 rounded-full px-3 py-1.5 text-[13px] text-white">
                Logo for Halo <span className="rounded-[5px] bg-[#D97757]/30 px-1.5 font-mono text-[11px] text-[#ffd2bf]">12d</span>
              </div>
            )}
            {i === 2 && (
              <div className="frost mt-10 flex items-center gap-2 rounded-full px-3 py-1.5 text-[13px] text-white">
                <span className="size-2 rounded-full bg-[#5BB98B]" /> Renew domains
              </div>
            )}
          </div>
        ))}
      </div>
    </div>
  );
}
