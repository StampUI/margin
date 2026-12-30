"use client";

import { useEffect, useState } from "react";
import { useTransform, type MotionValue } from "motion/react";

/**
 * How lit a pinned scene is: 0 while it is still below or already above the screen, 1 while it is pinned.
 * `around` is scroll progress with offset ["start end", "end start"], so neighbouring sections meet in the dark.
 */
export function useSceneLight(ref: React.RefObject<HTMLElement | null>, around: MotionValue<number>) {
  const [ratio, setRatio] = useState(0.25);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const measure = () => setRatio(window.innerHeight / (el.offsetHeight + window.innerHeight));
    measure();
    window.addEventListener("resize", measure);
    return () => window.removeEventListener("resize", measure);
  }, [ref]);
  // One screen of scroll is `ratio` of the range: fade in over the screen that brings the scene in, out over the one that takes it away.
  return useTransform(around, [ratio * 0.35, ratio, 1 - ratio, 1 - ratio * 0.35], [0, 1, 1, 0]);
}
