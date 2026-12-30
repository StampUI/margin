"use client";

import { useLayoutEffect, useRef, useState } from "react";
import { Tasks } from "./Tasks";
import { Accounts, Activity, Summary, Today } from "./Sections";
import { Composer } from "./Composer";
import { useUndoKey } from "./state";
import { motion, useReducedMotion } from "motion/react";

export type SectionKey = "tasks" | "today" | "accounts" | "activity" | "agent";

const TITLES: Record<Exclude<SectionKey, "agent">, string> = {
  tasks: "Tasks",
  today: "Today",
  accounts: "AI accounts",
  activity: "Activity",
};

/** Comes in from the edge out of focus and settles sharp, one section after another. */
function Arrive({ order, on, children }: { order: number; on: boolean; children: React.ReactNode }) {
  const reduce = useReducedMotion();
  if (!on || reduce) return <>{children}</>;
  return (
    <motion.div
      initial={{ opacity: 0, x: 46, filter: "blur(14px)" }}
      animate={{ opacity: 1, x: 0, filter: "blur(0px)", transitionEnd: { filter: "none" } }}
      transition={{ type: "spring", stiffness: 160, damping: 23, delay: 0.05 + order * 0.045 }}
    >
      {children}
    </motion.div>
  );
}

function Section({ k, children, dim, refFn }: { k: Exclude<SectionKey, "agent">; children: React.ReactNode; dim: boolean; refFn: (el: HTMLElement | null) => void }) {
  return (
    <section ref={refFn} aria-label={TITLES[k]} className="pt-2 pb-3 transition-opacity duration-500" style={{ opacity: dim ? 0.22 : 1 }}>
      <h3 className="mb-1 text-[11.5px] font-medium text-white/65">{TITLES[k]}</h3>
      {children}
    </section>
  );
}

/**
 * The Margin panel. `focus` turns it into a showcase: the content glides to one section
 * and the rest dims. Without it, it is the plain, scrollable panel.
 */
export function Panel({ focus = null, autoplay = false, arrive = false, className = "" }: { focus?: SectionKey | null; autoplay?: boolean; arrive?: boolean; className?: string }) {
  const refs = useRef<Partial<Record<SectionKey, HTMLElement | null>>>({});
  const viewport = useRef<HTMLDivElement>(null);
  const content = useRef<HTMLDivElement>(null);
  const [offset, setOffset] = useState(0);
  const onKeyDown = useUndoKey(true);
  const showcase = focus !== null;

  useLayoutEffect(() => {
    if (!focus) return setOffset(0);
    const max = Math.max(0, (content.current?.offsetHeight ?? 0) - (viewport.current?.clientHeight ?? 0));
    const el = focus === "agent" ? refs.current.activity : refs.current[focus];
    const want = focus === "tasks" ? 0 : el ? el.offsetTop - 64 : 0;
    setOffset(Math.min(max, Math.max(0, want)));
  }, [focus]);

  const dim = (k: SectionKey) => showcase && focus !== k;

  return (
    <div onKeyDown={onKeyDown} className={`panel relative flex flex-col overflow-hidden rounded-l-[24px] ${className}`}>
      <div aria-hidden className="grain absolute inset-0" />
      <div ref={viewport} className={`relative min-h-0 flex-1 ${showcase ? "overflow-hidden" : "no-scrollbar overflow-y-auto overscroll-contain"}`}>
        <div
          ref={content}
          className="px-5 pt-4"
          style={showcase ? { transform: `translate3d(0, ${-offset}px, 0)`, transition: "transform .8s cubic-bezier(.22,1,.36,1)" } : undefined}
        >
          <div className="pb-3.5 transition-opacity duration-500" style={{ opacity: showcase && focus !== "tasks" ? 0.22 : 1 }}>
            <Arrive on={arrive} order={0}>
              <Summary />
            </Arrive>
          </div>
          <Section k="tasks" dim={dim("tasks")} refFn={(el) => (refs.current.tasks = el)}>
            <Arrive on={arrive} order={1}>
              <Tasks />
            </Arrive>
          </Section>
          <Section k="today" dim={dim("today")} refFn={(el) => (refs.current.today = el)}>
            <Arrive on={arrive} order={2}>
              <Today />
            </Arrive>
          </Section>
          <Section k="accounts" dim={dim("accounts")} refFn={(el) => (refs.current.accounts = el)}>
            <Arrive on={arrive} order={3}>
              <Accounts />
            </Arrive>
          </Section>
          <Section k="activity" dim={dim("activity")} refFn={(el) => (refs.current.activity = el)}>
            <Arrive on={arrive} order={4}>
              <Activity />
            </Arrive>
          </Section>
          <div className="h-4" />
        </div>
      </div>
      <div
        className="relative p-2.5 transition-opacity duration-500"
        style={{ opacity: dim("agent") ? 0.3 : 1 }}
      >
        <Arrive on={arrive} order={5}>
          <Composer autoplay={autoplay} />
        </Arrive>
      </div>
    </div>
  );
}
