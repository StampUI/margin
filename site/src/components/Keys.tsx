"use client";

import { createContext, useContext, useEffect, useRef, useState } from "react";
import { KEYS, type Key } from "@/lib/features";

/** Keys as they lie on a Mac keyboard. They light up while the visitor holds the real one. */

const BY_CODE: Record<string, Key> = {
  AltLeft: "alt", AltRight: "alt", ShiftLeft: "shift", ShiftRight: "shift", ControlLeft: "ctrl", ControlRight: "ctrl", MetaLeft: "meta", MetaRight: "meta",
  Space: "space", Enter: "enter", NumpadEnter: "enter", Escape: "esc", Tab: "tab", Backspace: "del", Delete: "del",
  ArrowUp: "up", ArrowDown: "down", ArrowLeft: "left", ArrowRight: "right", Home: "home", End: "end",
};

/** Letters by what they type, so other layouts light the right cap. With Option held a letter types a sign, so then by place. */
function keyOf(e: KeyboardEvent): Key | undefined {
  if (BY_CODE[e.code]) return BY_CODE[e.code];
  const typed = !e.altKey && e.key.length === 1 ? e.key.toLowerCase() : e.code.replace(/^Key/, "").toLowerCase();
  const name = typed === "," || typed === "comma" ? "comma" : typed;
  return Object.hasOwn(KEYS, name) ? (name as Key) : undefined;
}

const NONE: ReadonlySet<Key> = new Set();
const Held = createContext<ReadonlySet<Key>>(NONE);

/** Watches the keyboard while it is on screen. It only looks: every key still does what the browser wants. */
export function KeyLight({ children, className }: { children: React.ReactNode; className?: string }) {
  const ref = useRef<HTMLDivElement>(null);
  const [held, setHeld] = useState(NONE);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    let seen = false;
    const clear = () => setHeld((h) => (h.size ? NONE : h));
    const io = new IntersectionObserver(([e]) => {
      seen = e.isIntersecting;
      if (!seen) clear();
    });
    io.observe(el);
    const down = (e: KeyboardEvent) => {
      const k = keyOf(e);
      if (seen && k && !e.repeat) setHeld((h) => new Set(h).add(k));
    };
    const up = (e: KeyboardEvent) => {
      const k = keyOf(e);
      // macOS sends no key up for a letter released while Cmd is down.
      if (k === "meta") return clear();
      // A letter pressed with Option comes up under another name, so letting go of Option lets go of the letters.
      setHeld((h) => (h.size ? new Set([...h].filter((x) => x !== k && !(k === "alt" && x.length === 1))) : h));
    };
    window.addEventListener("keydown", down, { passive: true });
    window.addEventListener("keyup", up, { passive: true });
    window.addEventListener("blur", clear);
    return () => {
      io.disconnect();
      window.removeEventListener("keydown", down);
      window.removeEventListener("keyup", up);
      window.removeEventListener("blur", clear);
    };
  }, []);
  return (
    <div ref={ref} className={className}>
      <Held.Provider value={held}>{children}</Held.Provider>
    </div>
  );
}

/** One combination. `press` shows it held, for a scene that plays by itself. */
export function Caps({ keys, big = false, press = false }: { keys: Key[]; big?: boolean; press?: boolean }) {
  const held = useContext(Held);
  const all = keys.every((k) => held.has(k));
  return (
    <span className="caps" data-big={big || undefined} data-all={all || press || undefined}>
      <span className="sr-only">{keys.map((k) => KEYS[k][1]).join(" ")}</span>
      {keys.map((k) => {
        const [sign, word] = KEYS[k];
        return (
          <kbd key={k} aria-hidden className="cap" data-key={k} data-on={press || held.has(k) || undefined}>
            <span>{sign}</span>
            {big && word !== sign && <small>{word.toLowerCase()}</small>}
          </kbd>
        );
      })}
    </span>
  );
}
