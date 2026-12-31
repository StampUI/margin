"use client";

import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { Panel } from "./panel/Panel";
import { PanelProvider } from "./panel/state";
import { IClose } from "./panel/icons";

type Ctx = {
  /** The overlay panel, opened by the clock anywhere below the hero. */
  open: boolean;
  setOpen: (v: boolean) => void;
  /** The panel that lives in the hero on wide screens. Non-modal. */
  hero: boolean;
  setHero: (v: boolean) => void;
  /** True when the clock should drive the hero panel instead of the overlay. */
  heroMode: boolean;
  /** Most of the hero is on screen. */
  heroInView: boolean;
  setHeroInView: (v: boolean) => void;
  wide: boolean;
  /** The clock: closes what is open, else opens the right panel. */
  toggle: () => void;
  openPanel: () => void;
  expanded: boolean;
  seen: boolean;
  /** Bumped by "Try it here" to move focus into the hero panel. */
  heroFocus: number;
  tryIt: () => void;
  clockRef: React.RefObject<HTMLButtonElement | null>;
};
const DesktopCtx = createContext<Ctx | null>(null);

export function useDesktop() {
  const c = useContext(DesktopCtx);
  if (!c) throw new Error("useDesktop outside Desktop");
  return c;
}

/**
 * The page is a desktop: it owns the panels the menu bar clock opens.
 * On wide screens the hero holds a panel of its own; only one panel is ever shown.
 */
export function Desktop({ children }: { children: React.ReactNode }) {
  const [open, setOpenState] = useState(false);
  const [hero, setHeroState] = useState(false);
  const [heroInView, setHeroInView] = useState(true);
  const [wide, setWide] = useState(false);
  const [seen, setSeen] = useState(false);
  const [heroFocus, setHeroFocus] = useState(0);
  const clockRef = useRef<HTMLButtonElement>(null);
  const arrived = useRef(false);
  const heroMode = wide && heroInView;

  useEffect(() => {
    const mq = window.matchMedia("(min-width: 1024px)");
    const on = () => setWide(mq.matches);
    on();
    mq.addEventListener("change", on);
    return () => mq.removeEventListener("change", on);
  }, []);

  const setOpen = useCallback((v: boolean) => {
    setOpenState(v);
    if (v) {
      setSeen(true);
      setHeroState(false);
    }
  }, []);
  const setHero = useCallback((v: boolean) => setHeroState(v), []);

  // Any panel that opens, by itself or not, counts as the clock being found.
  useEffect(() => {
    if (open || hero) setSeen(true);
  }, [open, hero]);

  const toggle = useCallback(() => {
    setSeen(true);
    if (open) setOpenState(false);
    else if (heroMode) setHeroState((h) => !h);
    else setOpen(true);
  }, [open, heroMode, setOpen]);

  const openPanel = useCallback(() => {
    if (open) return;
    if (heroMode) setHeroState(true);
    else setOpen(true);
  }, [open, heroMode, setOpen]);

  const tryIt = useCallback(() => {
    if (heroMode) {
      setHeroState(true);
      setHeroFocus((n) => n + 1);
    } else setOpen(true);
  }, [heroMode, setOpen]);

  // The hero panel arrives by itself, once, the first time the hero is seen on a wide screen.
  useEffect(() => {
    if (!heroMode || arrived.current || open) return;
    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const id = window.setTimeout(() => {
      arrived.current = true;
      setHeroState(true);
    }, reduce ? 0 : 900);
    return () => clearTimeout(id);
  }, [heroMode, open]);

  // Option + Shift + Space, same as the app.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.altKey && e.shiftKey && e.code === "Space") {
        e.preventDefault();
        toggle();
      } else if (e.key === "Escape") {
        if (open) setOpen(false);
        else if (hero && heroMode) setHeroState(false);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [open, hero, heroMode, toggle, setOpen]);

  const expanded = open || (hero && heroMode);
  const value = useMemo(
    () => ({ open, setOpen, hero, setHero, heroMode, heroInView, setHeroInView, wide, toggle, openPanel, expanded, seen, heroFocus, tryIt, clockRef }),
    [open, setOpen, hero, setHero, heroMode, heroInView, wide, toggle, openPanel, expanded, seen, heroFocus, tryIt],
  );
  return (
    <DesktopCtx.Provider value={value}>
      <PanelProvider>
        {children}
        <Overlay />
      </PanelProvider>
    </DesktopCtx.Provider>
  );
}

function Overlay() {
  const { open, setOpen, clockRef } = useDesktop();
  const reduce = useReducedMotion();
  const dialog = useRef<HTMLDivElement>(null);
  const wasOpen = useRef(false);

  useEffect(() => {
    if (open) {
      wasOpen.current = true;
      requestAnimationFrame(() => dialog.current?.focus({ preventScroll: true }));
    } else if (wasOpen.current) {
      wasOpen.current = false;
      clockRef.current?.focus({ preventScroll: true });
    }
  }, [open, clockRef]);

  const onKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === "Escape") {
      e.stopPropagation();
      setOpen(false);
      return;
    }
    if (e.key !== "Tab" || !dialog.current) return;
    const items = Array.from(
      dialog.current.querySelectorAll<HTMLElement>('button:not([disabled]), a[href], input, [tabindex]:not([tabindex="-1"])'),
    ).filter((el) => el.offsetParent !== null);
    if (!items.length) return;
    const first = items[0];
    const last = items[items.length - 1];
    if (e.shiftKey && (document.activeElement === first || document.activeElement === dialog.current)) {
      e.preventDefault();
      last.focus();
    } else if (!e.shiftKey && document.activeElement === last) {
      e.preventDefault();
      first.focus();
    }
  };

  return (
    <AnimatePresence>
      {open && (
        <>
          <motion.div
            key="scrim"
            aria-hidden
            onClick={() => setOpen(false)}
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.3 }}
            className="fixed inset-x-0 bottom-0 z-40 bg-black/25"
            style={{ top: "var(--menubar-h)" }}
          />
          <motion.div
            key="panel"
            ref={dialog}
            role="dialog"
            aria-modal="true"
            aria-label="Margin panel"
            tabIndex={-1}
            onKeyDown={onKeyDown}
            initial={reduce ? { opacity: 0 } : { x: "108%" }}
            animate={reduce ? { opacity: 1 } : { x: 0 }}
            exit={reduce ? { opacity: 0 } : { x: "108%" }}
            transition={reduce ? { duration: 0.15 } : { type: "spring", stiffness: 210, damping: 29 }}
            className="fixed right-0 bottom-0 z-50 flex w-[min(380px,100vw)] flex-col focus:outline-none"
            style={{ top: "var(--menubar-h)" }}
          >
            <Panel arrive className="h-full" />
            <button
              type="button"
              onClick={() => setOpen(false)}
              aria-label="Close panel"
              className="absolute top-2.5 right-3 grid size-7 place-items-center rounded-full text-white/60 hover:bg-white/10 hover:text-white"
            >
              <IClose size={13} />
            </button>
          </motion.div>
        </>
      )}
    </AnimatePresence>
  );
}
