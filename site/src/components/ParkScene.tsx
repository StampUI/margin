"use client";

import { useCallback, useEffect, useLayoutEffect, useRef, useState } from "react";
import { AnimatePresence, motion } from "motion/react";
import { PARK } from "@/lib/features";
import { useReduced } from "@/lib/useReduced";
import { Caps, KeyLight } from "./Keys";
import { IArrowUp } from "./panel/icons";
import { Tasks } from "./panel/Tasks";
import { useToday } from "./panel/state";

/**
 * Parking text, for real: the field is a text field, the shortcut works, and the rules are the app's own (DraftStore.swift, Draft.swift).
 * A selection is parked alone, an empty field gets the newest text back, and text put back stays in reach, dimmed.
 * It plays once by itself when it is first seen. Any key or click in it hands it over to the visitor.
 */

type Draft = { id: number; text: string; used: boolean };
type Line = { who: "me" | "agent"; text: string };

/** The visitor took over, or the scene is gone. */
const STOP = Symbol("stop");

const PROMPT = "Make the Northwind landing page calmer. One headline, softer light, and move the brand kit below the";
const THREAD: Line[] = [
  { who: "me", text: "Put the new headline on the landing page" },
  { who: "agent", text: "It is in the preview. What should change?" },
];
const NEWS: Line = { who: "agent", text: "The live site just lost its logo. Put the old file back?" };
const URGENT = "Yes, put it back now";
const DONE: Line = { who: "agent", text: "Done. The logo is back." };

export function ParkScene() {
  const reduce = useReduced();
  const today = useToday();
  const stage = useRef<HTMLDivElement>(null);
  const field = useRef<HTMLTextAreaElement>(null);
  const shelf = useRef<HTMLDivElement>(null);
  const [value, setValue] = useState(PROMPT);
  const [drafts, setDrafts] = useState<Draft[]>([]);
  const [lines, setLines] = useState<Line[]>(THREAD);
  const [press, setPress] = useState(false);
  const [flight, setFlight] = useState<{ id: number; text: string; back: boolean } | null>(null);
  const now = useRef({ value, drafts, lines });
  now.current = { value, drafts, lines };
  const count = useRef(0);
  const mine = useRef(false);
  /** Settles when the words that are on their way have landed. */
  const landed = useRef<Promise<unknown>>(Promise.resolve());
  const answer = useRef(0);

  const waiting = drafts.find((d) => !d.used);
  const sent = lines.slice(THREAD.length).some((l) => l.who === "me");

  const news = useCallback(() => setLines((l) => (l.includes(NEWS) ? l : [...l, NEWS])), []);

  const putBack = useCallback((d: Draft) => {
    const el = field.current, text = now.current.value;
    const at = el && document.activeElement === el ? [el.selectionStart, el.selectionEnd] : [text.length, text.length];
    const blank = !text.trim();
    setValue(blank ? d.text : text.slice(0, at[0]) + d.text + text.slice(at[1]));
    setDrafts((all) => tidy(all.map((x) => (x.id === d.id ? { ...x, used: true } : x)), d.id));
    setFlight({ id: ++count.current, text: d.text, back: true });
  }, []);

  const toggle = useCallback(() => {
    const el = field.current, { value: text, drafts: all } = now.current;
    const picked = el && document.activeElement === el && el.selectionEnd > el.selectionStart ? [el.selectionStart, el.selectionEnd] : [0, text.length];
    const cut = text.slice(picked[0], picked[1]);
    if (cut.trim()) {
      const id = ++count.current;
      setValue(text.slice(0, picked[0]) + text.slice(picked[1]));
      setDrafts(tidy([{ id, text: cut, used: false }, ...all]));
      setFlight({ id, text: cut, back: false });
      return;
    }
    const next = all.find((d) => !d.used);
    if (next) putBack(next);
  }, [putBack]);

  const send = useCallback((text: string) => {
    if (!text.trim()) return;
    const first = !now.current.lines.slice(THREAD.length).some((l) => l.who === "me");
    setLines((l) => [...l, { who: "me", text: text.trim() }]);
    setValue("");
    if (first) answer.current = window.setTimeout(() => setLines((l) => [...l, DONE]), 900);
  }, []);
  useEffect(() => () => clearTimeout(answer.current), []);

  /** The visitor takes over: nothing plays by itself any more. */
  const take = useCallback(() => {
    if (mine.current) return;
    mine.current = true;
    setPress(false);
    news();
  }, [news]);

  // Once, when most of it is on screen.
  useEffect(() => {
    const el = stage.current;
    if (!el) return;
    if (reduce) return news();
    let gone = false;
    // Every step waits for the one before it to be seen, so a slow machine plays it slower and never out of order.
    const play = async () => {
      const wait = async (ms: number) => {
        await new Promise((done) => setTimeout(done, ms));
        await new Promise(requestAnimationFrame);
        if (gone || mine.current) throw STOP;
      };
      const tap = async () => {
        setPress(true);
        await wait(140);
        toggle();
        await wait(280);
        setPress(false);
        await landed.current;
      };
      await wait(700);
      news();
      await wait(1600);
      await tap();
      await wait(700);
      for (let i = 1; i <= URGENT.length; i++) {
        setValue(URGENT.slice(0, i));
        await wait(38);
      }
      await wait(350);
      send(URGENT);
      await wait(2100);
      await tap();
      mine.current = true;
    };
    const io = new IntersectionObserver(([e]) => {
      if (!e.isIntersecting) return;
      io.disconnect();
      if (!mine.current) play().catch((e) => { if (e !== STOP) throw e; });
    }, { threshold: 0.7 });
    io.observe(el);
    return () => {
      gone = true;
      io.disconnect();
    };
  }, [reduce, news, toggle, send]);

  // The real shortcut, while the scene is on screen and no other field has the keyboard.
  useEffect(() => {
    const el = stage.current;
    if (!el) return;
    let seen = false;
    const io = new IntersectionObserver(([e]) => (seen = e.intersectionRatio >= 0.4), { threshold: [0, 0.4, 0.8] });
    io.observe(el);
    const key = (e: KeyboardEvent) => {
      if (!seen || e.code !== "KeyX" || !e.altKey || !e.shiftKey || e.metaKey || e.ctrlKey) return;
      const t = e.target as HTMLElement;
      if (t !== field.current && (t.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName))) return;
      e.preventDefault();
      if (e.repeat) return;
      take();
      toggle();
    };
    window.addEventListener("keydown", key);
    return () => {
      io.disconnect();
      window.removeEventListener("keydown", key);
    };
  }, [take, toggle]);

  // The words travel between the field and the panel.
  const ghost = useRef<HTMLParagraphElement>(null);
  useLayoutEffect(() => {
    const g = ghost.current, box = stage.current, from = field.current, to = shelf.current;
    if (!flight || !g || !box || !from || !to || reduce) return;
    const o = box.getBoundingClientRect(), a = from.getBoundingClientRect(), b = to.getBoundingClientRect();
    const type = getComputedStyle(from), size = parseFloat(type.fontSize);
    g.style.width = `${from.clientWidth - parseFloat(type.paddingLeft) - parseFloat(type.paddingRight)}px`;
    g.style.fontSize = type.fontSize;
    g.style.lineHeight = type.lineHeight;
    // From the lines in the field to the one line in the row, and the other way round.
    const line = parseFloat(type.lineHeight), k = parseFloat(getComputedStyle(to).fontSize) / size, w = g.clientWidth, h = Math.max(line, g.clientHeight);
    const room = Math.max(0, w - (b.width - 110) / k);
    const low = { transform: `translate3d(${a.left - o.left + parseFloat(type.paddingLeft)}px, ${a.top - o.top + parseFloat(type.paddingTop)}px, 0) scale(1)`, clipPath: "inset(0 0 0 0)" };
    const high = { transform: `translate3d(${b.left - o.left + 36}px, ${b.top - o.top + 19 - (line * k) / 2}px, 0) scale(${k.toFixed(3)})`, clipPath: `inset(0 ${room}px ${h - line}px 0)` };
    const [s, e] = flight.back ? [high, low] : [low, high];
    const run = g.animate([{ ...s, opacity: 1 }, { opacity: 1, offset: 0.86 }, { ...e, opacity: 0 }], { duration: 560, easing: "cubic-bezier(.55,.05,.15,1)", fill: "both" });
    landed.current = run.finished.catch(() => {});
    return () => run.cancel();
  }, [flight, reduce]);

  const hint = value.trim()
    ? sent && !waiting && drafts.length ? "Right where you left it." : waiting ? "Return sends it." : "Halfway through, and this comes first."
    : waiting ? (sent ? "Same keys, and your words are back." : "The field is free. Type the urgent thing.") : "Type something, then put it aside.";

  return (
    <KeyLight>
      <div ref={stage} role="group" aria-label="Try parking text, with sample data" className="park" data-parked={!!waiting || undefined} onPointerDown={take} onKeyDown={(e) => !["Tab", "Shift"].includes(e.key) && take()}>
        <div aria-hidden className="park-light park-light-field" />
        <div aria-hidden className="park-light park-light-panel" />

        <div className="park-app win">
          <div className="win-bar">
            <span className="win-lights" aria-hidden><i /><i /><i /></span>
            <span className="win-title">Northwind website</span>
          </div>
          <div className="park-thread" aria-live="polite">
            {lines.map((l, i) => (
              <motion.div key={i} initial={i < THREAD.length || reduce ? false : { opacity: 0, height: 0 }} animate={{ opacity: 1, height: "auto" }} transition={{ height: { duration: 0.32, ease: [0.22, 1, 0.36, 1] }, opacity: { duration: 0.25, delay: 0.1 } }}>
                <p data-who={l.who} data-news={(l === NEWS && !sent) || undefined}>{l.text}</p>
              </motion.div>
            ))}
          </div>
          <div className="park-field">
            <textarea
              ref={field}
              value={value}
              rows={3}
              aria-label="Message to the agent"
              placeholder={waiting && !sent ? URGENT : "Ask for a change"}
              spellCheck={false}
              autoComplete="off"
              onFocus={take}
              onChange={(e) => setValue(e.target.value)}
              onKeyDown={(e) => {
                if (e.key !== "Enter" || e.shiftKey || e.nativeEvent.isComposing) return;
                e.preventDefault();
                send(value.trim() ? value : waiting && !sent ? URGENT : "");
              }}
              data-land={(flight?.back && !reduce) || undefined}
              data-left={(flight && !flight.back && !reduce) || undefined}
            />
            <p aria-hidden key={flight?.id} className="park-caret" data-land={(flight && !reduce) || undefined}>{value}<i /></p>
            <button type="button" aria-label="Send" disabled={!value.trim() && !(waiting && !sent)} onClick={() => send(value.trim() ? value : URGENT)}>
              <IArrowUp size={14} />
            </button>
          </div>
        </div>

        <div className="park-panel panel">
          <div aria-hidden className="grain absolute inset-0" />
          <div className="relative">
            <p className="px-2 text-[12px] font-medium">
              <span className="text-white">{today ? today.toLocaleDateString("en-US", { weekday: "long" }) : "Thursday"}</span>{" "}
              <span className="text-faint">{today ? today.toLocaleDateString("en-US", { month: "short", day: "numeric" }) : "Dec 31"}</span>
            </p>
            <div ref={shelf} className="park-shelf">
              <AnimatePresence initial={false}>
                {drafts.map((d) => (
                  <motion.div key={d.id} initial={reduce ? false : { height: 0, opacity: 0 }} animate={{ height: 38, opacity: 1 }} exit={{ height: 0, opacity: 0 }} transition={{ duration: reduce ? 0 : 0.3, ease: [0.22, 1, 0.36, 1] }} className="overflow-hidden">
                    <button type="button" className="park-row" data-used={d.used || undefined} data-new={(!d.used && !reduce) || undefined} onClick={() => putBack(d)} title={d.text} aria-label={`Parked text: ${d.text}. ${d.used ? "Put back. Press to put it back again" : "Press to put it back"}`}>
                      <svg width="20" height="20" viewBox="0 0 20 20" aria-hidden><rect width="20" height="20" rx="5" fill="#5e50e0" /><path d="M8 6.500L4.600 10 8 13.500M12 6.500l3.400 3.500-3.400 3.500" fill="none" stroke="#fff" strokeWidth="1.600" strokeLinecap="round" strokeLinejoin="round" /></svg>
                      <span className="min-w-0 flex-1 truncate">{d.text}</span>
                      <span className="text-[11px] font-normal text-white/50">{d.used ? "put back" : "parked"}</span>
                    </button>
                  </motion.div>
                ))}
              </AnimatePresence>
            </div>
            <p className="mb-1 px-2 text-[11.5px] font-medium text-white/65">Tasks</p>
            <div className="park-tasks px-2"><Tasks limit={5} /></div>
          </div>
        </div>

        <p ref={ghost} aria-hidden className="park-ghost">{flight?.text}</p>
      </div>

      <div className="park-keys">
        <button type="button" onClick={() => { take(); toggle(); }} aria-label={value.trim() ? "Park the text, Option Shift X" : "Put the text back, Option Shift X"}>
          <Caps keys={PARK} big press={press} />
        </button>
        <p aria-live="polite">{hint}</p>
        <p className="park-clip"><span>Clipboard</span> alex@northwind.co</p>
      </div>
    </KeyLight>
  );
}

/** Newest first; at most two that were put back stay in reach, as in the app. The list shows four. */
function tidy(all: Draft[], last?: number): Draft[] {
  const used = all.filter((d) => d.used).sort((a, b) => Number(b.id === last) - Number(a.id === last) || b.id - a.id).slice(0, 2);
  return [...all.filter((d) => !d.used), ...used].slice(0, 4);
}
