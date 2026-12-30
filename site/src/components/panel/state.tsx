"use client";

import { createContext, useCallback, useContext, useEffect, useMemo, useReducer, useState } from "react";
import { demoTasks, type Task } from "@/lib/demo";
import type { Parsed } from "@/lib/quickadd";

type State = { tasks: Task[]; past: Task[][]; expanded: string[]; timer: { id: string; endsAt: number } | null };

type Action =
  | { type: "toggleTask"; id: string }
  | { type: "toggleStep"; id: string; step: string }
  | { type: "expand"; id: string }
  | { type: "add"; parsed: Parsed }
  | { type: "undo" }
  | { type: "timer"; id: string | null };

let added = 0;

function commit(state: State, tasks: Task[]): State {
  return { ...state, tasks, past: [...state.past.slice(-30), state.tasks] };
}

function reducer(state: State, a: Action): State {
  switch (a.type) {
    case "toggleTask":
      return commit(
        state,
        state.tasks.map((t) => {
          if (t.id !== a.id) return t;
          const done = !t.done;
          return { ...t, done, idleDays: 0, steps: t.steps.map((s) => ({ ...s, done: done ? true : s.done })) };
        }),
      );
    case "toggleStep":
      return commit(
        state,
        state.tasks.map((t) => {
          if (t.id !== a.id) return t;
          const steps = t.steps.map((s) => (s.id === a.step ? { ...s, done: !s.done } : s));
          return { ...t, steps, idleDays: 0, done: steps.length > 0 && steps.every((s) => s.done) };
        }),
      );
    case "expand":
      return { ...state, expanded: state.expanded.includes(a.id) ? state.expanded.filter((x) => x !== a.id) : [...state.expanded, a.id] };
    case "add": {
      const id = `new${++added}`;
      const task: Task = {
        id,
        title: a.parsed.title,
        steps: a.parsed.steps.map((title, i) => ({ id: `${id}s${i}`, title, done: false })),
        done: false,
        dueIn: a.parsed.dueIn,
        idleDays: 0,
      };
      return { ...commit(state, [task, ...state.tasks]), expanded: task.steps.length ? [...state.expanded, id] : state.expanded };
    }
    case "undo": {
      const prev = state.past[state.past.length - 1];
      return prev ? { ...state, tasks: prev, past: state.past.slice(0, -1) } : state;
    }
    case "timer":
      return { ...state, timer: a.id ? { id: a.id, endsAt: Date.now() + 25 * 60 * 1000 } : null };
  }
}

type Ctx = {
  state: State;
  dispatch: React.Dispatch<Action>;
  today: Date | null;
  greeting: string;
  canUndo: boolean;
};

const PanelCtx = createContext<Ctx | null>(null);

export function PanelProvider({ children }: { children: React.ReactNode }) {
  const [state, dispatch] = useReducer(reducer, { tasks: demoTasks, past: [], expanded: [], timer: null });
  const today = useToday();
  const greeting = !today ? "Good evening" : today.getHours() < 12 ? "Good morning" : today.getHours() < 18 ? "Good afternoon" : "Good evening";
  const value = useMemo(() => ({ state, dispatch, today, greeting, canUndo: state.past.length > 0 }), [state, today, greeting]);
  return <PanelCtx.Provider value={value}>{children}</PanelCtx.Provider>;
}

export function usePanel() {
  const ctx = useContext(PanelCtx);
  if (!ctx) throw new Error("usePanel outside PanelProvider");
  return ctx;
}

/** null on the server and the first client render, so markup always hydrates cleanly. */
export function useToday() {
  const [now, setNow] = useState<Date | null>(null);
  useEffect(() => {
    setNow(new Date());
    const id = setInterval(() => setNow(new Date()), 30_000);
    return () => clearInterval(id);
  }, []);
  return now;
}

export function useCountdown(endsAt: number | null) {
  const [, tick] = useState(0);
  useEffect(() => {
    if (!endsAt) return;
    const id = setInterval(() => tick((x) => x + 1), 1000);
    return () => clearInterval(id);
  }, [endsAt]);
  if (!endsAt) return null;
  const left = Math.max(0, Math.round((endsAt - Date.now()) / 1000));
  return `${Math.floor(left / 60)}:${String(left % 60).padStart(2, "0")}`;
}

export function useUndoKey(enabled: boolean) {
  const { dispatch } = usePanel();
  return useCallback(
    (e: React.KeyboardEvent) => {
      if (!enabled) return;
      if ((e.metaKey || e.ctrlKey) && !e.shiftKey && e.key.toLowerCase() === "z") {
        const target = e.target as HTMLElement;
        if (target.tagName === "INPUT" && (target as HTMLInputElement).value) return;
        e.preventDefault();
        dispatch({ type: "undo" });
      }
    },
    [dispatch, enabled],
  );
}
