"use client";

import { useId, useMemo, useState } from "react";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { dueLabel, resurface, type Task } from "@/lib/demo";
import { parseQuickAdd } from "@/lib/quickadd";
import { useCountdown, usePanel } from "./state";
import { IChevron, IPlus, ITimer } from "./icons";

export function Ring({ progress, done, size = 18 }: { progress: number; done: boolean; size?: number }) {
  const r = size / 2 - 1.5;
  const c = 2 * Math.PI * r;
  return (
    <svg width={size} height={size} viewBox={`0 0 ${size} ${size}`} aria-hidden className="shrink-0">
      <circle cx={size / 2} cy={size / 2} r={r} fill={done ? "#5BB98B" : "none"} stroke="rgba(255,255,255,.28)" strokeWidth="1.4" />
      {!done && progress > 0 && (
        <circle
          cx={size / 2}
          cy={size / 2}
          r={r}
          fill="none"
          stroke="#5BB98B"
          strokeWidth="2"
          strokeLinecap="round"
          strokeDasharray={`${c * progress} ${c}`}
          transform={`rotate(-90 ${size / 2} ${size / 2})`}
          style={{ transition: "stroke-dasharray .4s cubic-bezier(.22,1,.36,1)" }}
        />
      )}
      {done && <path d={`M${size * 0.3} ${size * 0.52}l${size * 0.14} ${size * 0.14} ${size * 0.26}-${size * 0.3}`} stroke="#0b0c0e" strokeWidth="1.8" fill="none" strokeLinecap="round" strokeLinejoin="round" />}
    </svg>
  );
}

function TaskRow({ task, risen }: { task: Task; risen: boolean }) {
  const { state, dispatch, today } = usePanel();
  const reduce = useReducedMotion();
  const open = state.expanded.includes(task.id);
  const doneSteps = task.steps.filter((s) => s.done).length;
  const progress = task.steps.length ? doneSteps / task.steps.length : 0;
  const due = dueLabel(task.dueIn, today);
  const timing = state.timer?.id === task.id;
  const clock = useCountdown(timing ? state.timer!.endsAt : null);
  const stepsId = useId();

  return (
    <motion.li layout={reduce ? false : "position"} transition={{ type: "spring", stiffness: 420, damping: 38 }} className="list-none">
      <div className={`group flex items-center gap-2.5 rounded-[10px] px-2 py-[7px] transition-colors hover:bg-white/[.045] ${task.done ? "opacity-45" : ""}`}>
        <button
          type="button"
          onClick={() => dispatch({ type: "toggleTask", id: task.id })}
          aria-pressed={task.done}
          aria-label={`${task.done ? "Reopen" : "Complete"} ${task.title}${task.steps.length ? `, ${doneSteps} of ${task.steps.length} steps done` : ""}`}
          className="grid place-items-center rounded-full"
        >
          <Ring progress={progress} done={task.done} />
        </button>
        <span className={`min-w-0 flex-1 truncate text-[13px] leading-5 ${task.done ? "text-dim line-through" : "text-white"}`}>{task.title}</span>
        {risen && !task.done && (
          <span className="rounded-[5px] bg-[#D97757]/15 px-1.5 py-px font-mono text-[10.5px] font-medium text-[#F0A283]" title={`Untouched for ${task.idleDays} days`}>
            {task.idleDays}d
          </span>
        )}
        {timing && clock ? (
          <button type="button" onClick={() => dispatch({ type: "timer", id: null })} aria-label={`Stop focus timer, ${clock} left`} className="rounded-[5px] bg-[#5BB98B]/15 px-1.5 py-px font-mono text-[10.5px] text-[#7fd3a8] tabular-nums">
            {clock}
          </button>
        ) : (
          <button
            type="button"
            onClick={() => dispatch({ type: "timer", id: task.id })}
            aria-label={`Start a 25 minute focus timer for ${task.title}`}
            className="grid size-5 place-items-center rounded-md text-dim opacity-0 transition-opacity group-hover:opacity-100 focus-visible:opacity-100 hover:text-white"
          >
            <ITimer size={13} />
          </button>
        )}
        {due && !task.done && <span className={`text-[11.5px] tabular-nums ${task.dueIn !== null && task.dueIn <= 0 ? "text-[#F0A283]" : "text-dim"}`}>{due}</span>}
        {task.steps.length > 0 && (
          <button
            type="button"
            onClick={() => dispatch({ type: "expand", id: task.id })}
            aria-expanded={open}
            aria-controls={stepsId}
            aria-label={`${open ? "Hide" : "Show"} steps for ${task.title}`}
            className="grid size-5 place-items-center rounded-md text-dim hover:text-white"
          >
            <IChevron size={12} style={{ transform: open ? "rotate(90deg)" : "none", transition: "transform .2s" }} />
          </button>
        )}
      </div>
      <AnimatePresence initial={false}>
        {open && task.steps.length > 0 && (
          <motion.ul
            id={stepsId}
            initial={reduce ? { opacity: 0 } : { opacity: 0, height: 0 }}
            animate={reduce ? { opacity: 1 } : { opacity: 1, height: "auto" }}
            exit={reduce ? { opacity: 0 } : { opacity: 0, height: 0 }}
            transition={{ duration: 0.22, ease: [0.22, 1, 0.36, 1] }}
            className="overflow-hidden pl-[34px]"
          >
            {task.steps.map((st) => (
              <li key={st.id} className="flex items-center gap-2 py-[3px]">
                <button
                  type="button"
                  onClick={() => dispatch({ type: "toggleStep", id: task.id, step: st.id })}
                  aria-pressed={st.done}
                  aria-label={`${st.done ? "Undo" : "Done"}: ${st.title}`}
                  className={`grid size-[13px] place-items-center rounded-full border ${st.done ? "border-[#5BB98B] bg-[#5BB98B]" : "border-white/25"}`}
                >
                  {st.done && (
                    <svg width="9" height="9" viewBox="0 0 10 10" aria-hidden>
                      <path d="M2 5.2l2 2 4-4.4" stroke="#0b0c0e" strokeWidth="1.6" fill="none" strokeLinecap="round" />
                    </svg>
                  )}
                </button>
                <span className={`text-[12.5px] ${st.done ? "text-faint line-through" : "text-[#c9cbd0]"}`}>{st.title}</span>
              </li>
            ))}
          </motion.ul>
        )}
      </AnimatePresence>
    </motion.li>
  );
}

export const QUICK_ADD_EXAMPLE = "Northwind website: logo, landing page, brand kit friday";

function QuickAdd() {
  const { dispatch, today } = usePanel();
  const [value, setValue] = useState("");
  const id = useId();
  const parsed = useMemo(() => parseQuickAdd(value, today ?? new Date()), [value, today]);
  const due = parsed ? dueLabel(parsed.dueIn, today) : null;

  return (
    <form
      onSubmit={(e) => {
        e.preventDefault();
        if (!parsed) return;
        dispatch({ type: "add", parsed });
        setValue("");
      }}
      className="mb-0.5"
    >
      <div className="flex items-center gap-2.5 -mx-2 rounded-[10px] px-2 py-[6px] transition-colors hover:bg-white/[.045] focus-within:bg-white/[.06]">
        <IPlus size={14} className="ml-0.5 shrink-0 text-dim" />
        <label htmlFor={id} className="sr-only">
          Quick add a task
        </label>
        <input
          id={id}
          value={value}
          onChange={(e) => setValue(e.target.value)}
          placeholder="Add a task"
          autoComplete="off"
          spellCheck={false}
          className="min-w-0 flex-1 bg-transparent text-[13px] text-white placeholder:text-[#7d8088] focus:outline-none"
        />
        {!value && (
          <button type="button" onClick={() => setValue(QUICK_ADD_EXAMPLE)} className="shrink-0 rounded-md px-1.5 text-[11px] text-dim hover:text-white">
            Try one
          </button>
        )}
      </div>
      <div aria-live="polite" className="min-h-0">
        {parsed && value && (
          <div className="flex flex-wrap items-center gap-1 px-2 pt-1.5 text-[11px]">
            <span className="rounded-[5px] bg-white/[.07] px-1.5 py-px text-white">{parsed.title}</span>
            {parsed.steps.length > 0 && <span className="rounded-[5px] bg-[#5BB98B]/15 px-1.5 py-px text-[#86d6ad]">{parsed.steps.length} steps</span>}
            {due && <span className="rounded-[5px] bg-[#D97757]/15 px-1.5 py-px text-[#F0A283]">{due}</span>}
            <span className="ml-auto text-faint">Return to add</span>
          </div>
        )}
      </div>
    </form>
  );
}

export function Tasks({ limit }: { limit?: number }) {
  const { state } = usePanel();
  const { list, risenId } = useMemo(() => resurface(state.tasks), [state.tasks]);
  const shown = limit ? list.slice(0, limit) : list;
  return (
    <div>
      <QuickAdd />
      <ul className="-mx-2">
        {shown.map((t) => (
          <TaskRow key={t.id} task={t} risen={t.id === risenId} />
        ))}
      </ul>
    </div>
  );
}
