"use client";

import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { Panel } from "./panel/Panel";
import { PanelProvider } from "./panel/state";
import { IClose } from "./panel/icons";

type Ctx = { open: boolean; setOpen: (v: boolean) => void; toggle: () => void; seen: boolean; clockRef: React.RefObject<HTMLButtonElement | null> };
const DesktopCtx = createContext<Ctx | null>(null);

export function useDesktop() {
  const c = useContext(DesktopCtx);
  if (!c) throw new Error("useDesktop outside Desktop");
  return c;
}

/** The page is a desktop: it owns the panel that the menu bar clock opens. */
export function Desktop({ children }: { children: React.ReactNode }) {
  const [open, setOpenState] = useState(false);
  const [seen, setSeen] = useState(false);
  const clockRef = useRef<HTMLButtonElement>(null);
  const setOpen = useCallback((v: boolean) => {
    setOpenState(v);
    if (v) setSeen(true);
  }, []);
  const toggle = useCallback(() => setOpen(!open), [open, setOpen]);

  // Option + Shift + Space, same as the app.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.altKey && e.shiftKey && e.code === "Space") {
        e.preventDefault();
        setOpen(!open);
      } else if (open && e.key === "Escape") {
        setOpen(false);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [open, setOpen]);

  const value = useMemo(() => ({ open, setOpen, toggle, seen, clockRef }), [open, setOpen, toggle, seen]);
  return (
    <DesktopCtx.Provider value={value}>
      {children}
      <Overlay />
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
            <PanelProvider>
              <Panel arrive className="h-full" />
            </PanelProvider>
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
