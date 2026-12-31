"use client";

import { useRef, useState } from "react";
import Link from "next/link";
import { motion, useScroll, useTransform } from "motion/react";
import { site } from "@/config";
import { preview, WALLPAPERS } from "@/lib/wallpapers";
import { useReduced } from "@/lib/useReduced";
import { Footer } from "./Footer";
import { Mac } from "./mac/Mac";
import { IGitHub } from "./panel/icons";

/** The page ends on a laptop that opens as you arrive. You can turn it, and use the Margin on its screen. */
export function Finale() {
  const ref = useRef<HTMLElement>(null);
  const reduce = useReduced();
  const [wallpaper, setWallpaper] = useState<string>("drift");
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start end", "end end"] });
  const open = useTransform(scrollYProgress, [0.42, 0.86], [0, 1]);
  const light = useTransform(scrollYProgress, [0.35, 0.9], [0.15, 1]);

  return (
    <section ref={ref} aria-labelledby="finale-title" className="relative flex min-h-[100svh] flex-col overflow-hidden bg-ink pt-[9svh]">
      <motion.div aria-hidden className="finale-sky" style={reduce ? undefined : { opacity: light }} />
      <div aria-hidden className="grain absolute inset-0" />
      <div className="relative z-10 flex flex-col items-center px-5 text-center">
        <h2 id="finale-title" className="finale-title text-[44px] leading-[1.04] font-semibold tracking-[-0.035em] sm:text-[76px] 3xl:text-[96px]">
          Click the clock.
          <br />
          See your day.
        </h2>
        <a
          href={site.primary.href}
          target="_blank"
          rel="noopener noreferrer"
          className="mt-9 flex h-12 items-center gap-2 rounded-full bg-white px-6 text-[15px] font-semibold text-[#0a0f16] transition-transform hover:scale-[1.02] active:scale-[.98]"
        >
          <IGitHub size={17} /> {site.primary.label}
        </a>
        <p className="mt-4 text-[13.5px] text-white/70">Free and open source. macOS 14 or later.</p>
      </div>
      <div className="relative mt-14">
        <Mac open={open} still={reduce} wallpaper={wallpaper} />
      </div>
      <div className="swatches relative z-10 mt-8" role="group" aria-label="Wallpaper on the laptop">
        {WALLPAPERS.map((w) => (
          <button key={w.id} type="button" aria-pressed={w.id === wallpaper} aria-label={w.name} title={w.name} onClick={() => setWallpaper(w.id)} style={{ backgroundImage: `url(${preview(w.id)})` }} />
        ))}
        <Link href="/wallpapers" className="ml-3 text-[13.5px] text-white/70 hover:text-white">
          Get them in 4K
        </Link>
      </div>
      <Footer />
    </section>
  );
}
