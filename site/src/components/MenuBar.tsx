"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { site } from "@/config";
import { useDesktop } from "./Desktop";
import { Mark } from "./Mark";

/** Fired by a scene when something lands in the clock. */
export const CLOCK_PULSE = "margin:clock-pulse";

function useClock() {
  const [now, setNow] = useState<Date | null>(null);
  useEffect(() => {
    setNow(new Date());
    const id = setInterval(() => setNow(new Date()), 1000);
    return () => clearInterval(id);
  }, []);
  return now;
}

type Row = { label: string; href?: string; external?: boolean; hint?: string; run?: "panel" } | null;
type Menu = { id: string; label: string; title: React.ReactNode; rows: Row[] };

const GO: Row[] = [
  { label: "Tour", href: "#tour", hint: "⌥1" },
  { label: "Quick Add", href: "#quick-add", hint: "⌥2" },
  { label: "Resurfacing", href: "#resurfacing", hint: "⌥3" },
  { label: "Next Call", href: "#next-call", hint: "⌥4" },
  { label: "Agents Waiting", href: "#waiting", hint: "⌥5" },
  { label: "Agent Limits", href: "#quota", hint: "⌥6" },
  { label: "Parking Text", href: "#park", hint: "⌥7" },
  { label: "Privacy", href: "#private", hint: "⌥8" },
  { label: "End of the Day", href: "#day-close", hint: "⌥9" },
  { label: "Source", href: "#source", hint: "⌥0" },
  null,
  { label: "Features and Shortcuts", href: "/features" },
  { label: "Wallpapers", href: "/wallpapers" },
];
const MARGIN: Row[] = [
  { label: "About Margin", href: "#top" },
  { label: "Open the Panel", run: "panel", hint: "⌥⇧Space" },
  null,
  { label: "View on GitHub", href: site.repo, external: true },
];
const HELP: Row[] = [
  { label: "Keyboard Shortcuts", href: "/features#shortcuts" },
  { label: "Read the Docs", href: site.docs, external: true },
  { label: "Report an Issue", href: site.issues, external: true },
];

const MENUS: Menu[] = [
  {
    id: "mark",
    label: "StampUI",
    title: <Mark size={15} />,
    rows: [
      { label: "A StampUI Project", href: site.stampui, external: true },
      { label: "MIT License", href: site.license, external: true },
    ],
  },
  { id: "margin", label: "Margin", title: <span className="font-semibold">Margin</span>, rows: MARGIN },
  { id: "go", label: "Go", title: "Go", rows: GO },
  { id: "help", label: "Help", title: "Help", rows: HELP },
];

/** Phones: mark and name are one title, and every menu folds into it. */
const FOLDED: Menu = {
  id: "all",
  label: "Margin",
  title: (
    <span className="flex items-center gap-[9px]">
      <Mark size={15} />
      <span className="font-semibold">Margin</span>
    </span>
  ),
  rows: [MARGIN[0], MARGIN[1], null, ...GO.map((r) => r && { ...r, hint: undefined }), null, MARGIN[3], ...HELP],
};

/* SF Symbols proportions at the menu bar's 13px. */
const StatusIcons = () => (
  <span className="hidden items-center gap-[19px] pr-[9px] sm:flex" aria-hidden>
    <svg width="27" height="13" viewBox="0 0 27 13" fill="none">
      <rect x=".6" y=".6" width="22.4" height="11.8" rx="3.7" stroke="currentColor" strokeOpacity=".42" strokeWidth="1.1" />
      <rect x="2.4" y="2.4" width="14.2" height="8.2" rx="2.1" fill="currentColor" />
      <path d="M24.6 4.4c.9.2 1.5 1.1 1.5 2.1s-.6 1.9-1.5 2.1z" fill="currentColor" fillOpacity=".42" />
    </svg>
    <svg width="18" height="14" viewBox="0 0 18 14" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round">
      <path d="M2.3 5A10 10 0 0 1 15.7 5" />
      <path d="M4.7 7.8a6.4 6.4 0 0 1 8.6 0" />
      <path d="M9 12.7 7 10.3a3 3 0 0 1 4 0z" fill="currentColor" strokeWidth="1.2" strokeLinejoin="round" />
    </svg>
    <svg width="15" height="15" viewBox="0 0 15 15" fill="none" stroke="currentColor">
      <circle cx="6.3" cy="6.3" r="4.9" strokeWidth="1.6" />
      <path d="M10 10l3.6 3.6" strokeWidth="1.9" strokeLinecap="round" />
    </svg>
    <svg width="17" height="14" viewBox="0 0 17 14" fill="none" stroke="currentColor" strokeWidth="1.25">
      <rect x=".9" y=".9" width="15.2" height="5.2" rx="2.6" />
      <rect x=".9" y="7.9" width="15.2" height="5.2" rx="2.6" />
      <circle cx="4.4" cy="3.5" r="1.6" fill="currentColor" stroke="none" />
      <circle cx="12.6" cy="10.5" r="1.6" fill="currentColor" stroke="none" />
    </svg>
  </span>
);

export function MenuBar() {
  const { expanded, toggle, openPanel, seen, clockRef, heroMode, heroInView, wide } = useDesktop();
  const now = useClock();
  const hoverTimer = useRef<number | null>(null);
  const pulse = useRef<HTMLSpanElement>(null);

  const day = now ? now.toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric" }).replace(",", "") : "Thu Dec 31";
  const time = now ? now.toLocaleTimeString("en-US", { hour: "numeric", minute: "2-digit" }) : "9:41 AM";

  const onEnter = (e: React.PointerEvent) => {
    if (e.pointerType !== "mouse" || expanded) return;
    hoverTimer.current = window.setTimeout(openPanel, 450);
  };
  const onLeave = () => {
    if (hoverTimer.current) clearTimeout(hoverTimer.current);
  };

  // A soft breath of light each time a scene drops something into the clock.
  useEffect(() => {
    const on = () => {
      const el = pulse.current;
      if (!el || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
      el.animate(
        [
          { opacity: 0, transform: "scale(.85)" },
          { opacity: 1, transform: "scale(1)", offset: 0.25 },
          { opacity: 0, transform: "scale(1.25)" },
        ],
        { duration: 900, easing: "cubic-bezier(.22,1,.36,1)" },
      );
    };
    window.addEventListener(CLOCK_PULSE, on);
    return () => window.removeEventListener(CLOCK_PULSE, on);
  }, []);

  // One quiet breath on the clock, once, if nobody has opened the panel yet. Never a loop.
  useEffect(() => {
    if (seen) return;
    const id = window.setTimeout(() => window.dispatchEvent(new Event(CLOCK_PULSE)), 1400);
    return () => clearTimeout(id);
  }, [seen]);

  // The phone hint goes for good once the hero is left behind or the page is touched.
  const [hintGone, setHintGone] = useState(false);
  useEffect(() => {
    if (!heroInView) setHintGone(true);
  }, [heroInView]);
  useEffect(() => {
    if (hintGone) return;
    const gone = () => setHintGone(true);
    const opts = { once: true, passive: true } as const;
    window.addEventListener("pointerdown", gone, opts);
    window.addEventListener("keydown", gone, opts);
    return () => {
      window.removeEventListener("pointerdown", gone);
      window.removeEventListener("keydown", gone);
    };
  }, [hintGone]);

  // ⌥1 to ⌥9, then ⌥0, jump to the sections, as the Go menu says.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (!e.altKey || e.metaKey || e.ctrlKey || e.shiftKey) return;
      const t = e.target as HTMLElement | null;
      if (t && (t.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName))) return;
      const n = /^Digit([0-9])$/.exec(e.code);
      const row = n && GO[(Number(n[1]) + 9) % 10];
      if (!row?.href) return;
      e.preventDefault();
      document.querySelector(row.href)?.scrollIntoView();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  return (
    <header className="menubar fixed inset-x-0 top-0 z-[60] flex h-[var(--menubar-h)] items-center justify-between pr-[7px] pl-[7px] text-white">
      <div aria-hidden className="menubar-shade" />
      <Menus menus={MENUS} className="hidden sm:flex" onPanel={openPanel} />
      <Menus menus={[FOLDED]} className="flex sm:hidden" onPanel={openPanel} />
      <div className="relative flex items-center">
        <StatusIcons />
        <div className="relative">
          <button
            ref={clockRef}
            type="button"
            onClick={toggle}
            onPointerEnter={onEnter}
            onPointerLeave={onLeave}
            data-clock
            aria-expanded={expanded}
            aria-haspopup={heroMode ? undefined : "dialog"}
            aria-label={`${day}, ${time}. ${expanded ? "Close" : "Open"} the Margin panel`}
            className="menubar-title whitespace-pre tabular-nums"
          >
            <span ref={pulse} aria-hidden className="clock-pulse" />
            <span className="relative">
              <span className="hidden sm:inline">{day}  </span>
              {time}
            </span>
          </button>
          <ClockHint hidden={seen || expanded || wide || hintGone} />
        </div>
      </div>
    </header>
  );
}

/** A real menu bar: click a title to open, hover across titles while one is open, full keyboard support. */
function Menus({ menus, className, onPanel }: { menus: Menu[]; className: string; onPanel: () => void }) {
  const [open, setOpen] = useState<number | null>(null);
  const [active, setActive] = useState(-1);
  const root = useRef<HTMLDivElement>(null);
  const titles = useRef<(HTMLButtonElement | null)[]>([]);
  const rows = useRef<(HTMLElement | null)[]>([]);

  const live = (m: number) => menus[m].rows.flatMap((r, i) => (r ? [i] : []));

  const show = useCallback(
    (m: number | null, row: "first" | "last" | "none" = "none") => {
      setOpen(m);
      if (m === null) return setActive(-1);
      const items = menus[m].rows.flatMap((r, i) => (r ? [i] : []));
      setActive(row === "first" ? items[0] : row === "last" ? items[items.length - 1] : -1);
    },
    [menus],
  );

  // Keyboard focus follows the highlighted row.
  useEffect(() => {
    if (open !== null && active >= 0) rows.current[active]?.focus({ preventScroll: true });
  }, [open, active]);

  useEffect(() => {
    if (open === null) return;
    const away = (e: PointerEvent) => {
      if (!root.current?.contains(e.target as Node)) show(null);
    };
    document.addEventListener("pointerdown", away);
    return () => document.removeEventListener("pointerdown", away);
  }, [open, show]);

  const close = (refocus = true) => {
    const m = open;
    show(null);
    if (refocus && m !== null) titles.current[m]?.focus({ preventScroll: true });
  };

  const onTitleKey = (e: React.KeyboardEvent, m: number) => {
    const n = menus.length;
    const go = (to: number) => {
      titles.current[to]?.focus();
      if (open !== null) show(to, "first");
    };
    if (e.key === "ArrowRight") go((m + 1) % n);
    else if (e.key === "ArrowLeft") go((m - 1 + n) % n);
    else if (e.key === "Home") go(0);
    else if (e.key === "End") go(n - 1);
    else if (e.key === "ArrowDown" || e.key === "Enter" || e.key === " ") show(m, "first");
    else if (e.key === "ArrowUp") show(m, "last");
    else if (e.key === "Escape" && open !== null) close();
    else return;
    e.preventDefault();
    e.stopPropagation();
  };

  const onMenuKey = (e: React.KeyboardEvent, m: number) => {
    const items = live(m);
    const at = items.indexOf(active);
    const n = menus.length;
    if (e.key === "ArrowDown") setActive(items[(at + 1) % items.length]);
    else if (e.key === "ArrowUp") setActive(items[at <= 0 ? items.length - 1 : at - 1]);
    else if (e.key === "Home") setActive(items[0]);
    else if (e.key === "End") setActive(items[items.length - 1]);
    else if ((e.key === "ArrowRight" || e.key === "ArrowLeft") && n > 1) {
      const to = (m + (e.key === "ArrowRight" ? 1 : n - 1)) % n;
      titles.current[to]?.focus({ preventScroll: true });
      show(to, "first");
    } else if (e.key === "Escape") close();
    else if (e.key === "Enter" || e.key === " ") rows.current[active]?.click();
    else if (e.key === "Tab") return show(null);
    else return;
    e.preventDefault();
    e.stopPropagation();
  };

  const pick = (row: NonNullable<Row>) => {
    show(null);
    if (row.run === "panel") onPanel();
  };

  return (
    <div ref={root} role="menubar" aria-label="Site" className={`relative min-w-0 items-center ${className}`}>
      {menus.map((menu, m) => {
        const on = open === m;
        return (
          <div key={menu.id} className="relative">
            <button
              ref={(el) => {
                titles.current[m] = el;
              }}
              type="button"
              role="menuitem"
              aria-haspopup="menu"
              aria-expanded={on}
              aria-label={menu.label}
              tabIndex={m === 0 ? 0 : -1}
              onClick={(e) => (on ? show(null) : show(m, e.detail === 0 ? "first" : "none"))}
              onPointerEnter={() => {
                if (open === null || open === m) return;
                titles.current[m]?.focus({ preventScroll: true });
                show(m);
              }}
              onKeyDown={(e) => onTitleKey(e, m)}
              className="menubar-title"
            >
              {menu.title}
            </button>
            {on && (
              <div role="menu" aria-label={menu.label} className="mac-menu" onKeyDown={(e) => onMenuKey(e, m)} onPointerLeave={() => setActive(-1)}>
                {menu.rows.map((row, i) =>
                  row ? (
                    <MenuRow
                        key={row.label}
                        row={row}
                        on={active === i}
                        refFn={(el) => {
                          rows.current[i] = el;
                        }}
                        onHover={() => setActive(i)}
                        onPick={() => pick(row)}
                      />
                  ) : (
                    <div key={`sep${i}`} role="separator" className="mac-sep" />
                  ),
                )}
              </div>
            )}
          </div>
        );
      })}
    </div>
  );
}

function MenuRow({ row, on, refFn, onHover, onPick }: { row: NonNullable<Row>; on: boolean; refFn: (el: HTMLElement | null) => void; onHover: () => void; onPick: () => void }) {
  const inner = (
    <>
      <span className="truncate">{row.label}</span>
      {row.external ? (
        <svg aria-hidden width="9" height="9" viewBox="0 0 9 9" className="mac-key" fill="none" stroke="currentColor" strokeWidth="1.3" strokeLinecap="round">
          <path d="M2.5 1.5h5v5M7.3 1.7 1.5 7.5" />
        </svg>
      ) : (
        row.hint && <span className="mac-key">{row.hint}</span>
      )}
    </>
  );
  const common = { role: "menuitem", tabIndex: -1, "data-on": on, onPointerMove: () => !on && onHover(), className: "mac-row" } as const;
  if (row.href)
    return (
      <a ref={refFn} href={row.href} onClick={onPick} {...(row.external ? { target: "_blank", rel: "noopener noreferrer" } : {})} {...common}>
        {inner}
      </a>
    );
  return (
    <button ref={refFn} type="button" onClick={onPick} {...common}>
      {inner}
    </button>
  );
}

function ClockHint({ hidden }: { hidden: boolean }) {
  return (
    <div
      aria-hidden
      className="pointer-events-none absolute top-[calc(100%+12px)] right-1 flex flex-col items-end font-sans transition-opacity duration-500 lg:hidden"
      style={{ opacity: hidden ? 0 : 1 }}
    >
      <svg width="10" height="6" viewBox="0 0 10 6" className="mr-5 -mb-px">
        <path d="M0 6L5 0l5 6" fill="rgba(255,255,255,.18)" />
      </svg>
      <span className="frost rounded-full px-3 py-1 text-[12px] font-medium whitespace-nowrap text-white">Click the clock</span>
    </div>
  );
}
