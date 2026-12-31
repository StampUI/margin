"use client";

import { useLayoutEffect, useRef, useState } from "react";

/**
 * Plays the motion inside it once, when most of it is on screen. The rules are in globals.css under [data-run].
 * Without JavaScript, or with reduced motion, there is no [data-run] and the last frame simply stands there.
 */
export function Play({ children, className }: { children: React.ReactNode; className?: string }) {
  const ref = useRef<HTMLDivElement>(null);
  const [run, setRun] = useState<"wait" | "go">();
  useLayoutEffect(() => {
    const el = ref.current;
    if (!el || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    // Already scrolled past: leave it finished.
    if (el.getBoundingClientRect().bottom < 0) return;
    setRun("wait");
    const io = new IntersectionObserver(([e]) => {
      if (!e.isIntersecting) return;
      io.disconnect();
      setRun("go");
    }, { threshold: 0.6 });
    io.observe(el);
    return () => io.disconnect();
  }, []);
  return <div ref={ref} data-run={run} className={className}>{children}</div>;
}
