"use client";

import { useEffect, useState } from "react";

/** prefers-reduced-motion, false on the server and the first client render so markup hydrates cleanly. */
export function useReduced() {
  const [reduce, setReduce] = useState(false);
  useEffect(() => {
    const m = window.matchMedia("(prefers-reduced-motion: reduce)");
    const on = () => setReduce(m.matches);
    on();
    m.addEventListener("change", on);
    return () => m.removeEventListener("change", on);
  }, []);
  return reduce;
}
