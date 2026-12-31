"use client";

import { useEffect, useRef, useState } from "react";
import { IHome } from "./panel/icons";
import { Ring } from "./panel/Tasks";

type P = React.SVGProps<SVGSVGElement> & { size?: number };
const IEye = ({ size = 16, off, ...p }: P & { off?: boolean }) => (
  <svg width={size} height={size} viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round" aria-hidden {...p}>
    <path d="M1.6 8s2.3-4.4 6.4-4.4S14.4 8 14.4 8s-2.3 4.4-6.4 4.4S1.6 8 1.6 8z" />
    <circle cx="8" cy="8" r="1.9" />
    {off && <path d="M2.6 2.6l10.8 10.8" />}
  </svg>
);
const IMic = ({ size = 16, ...p }: P) => (
  <svg width={size} height={size} viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round" aria-hidden {...p}>
    <rect x="5.6" y="1.6" width="4.8" height="8" rx="2.4" />
    <path d="M3.4 7.6a4.6 4.6 0 0 0 9.2 0M8 12.2v2.2" />
  </svg>
);

const LINES = [
  { icon: IHome, text: "Everything stays on your Mac." },
  { icon: IEye, text: "Blur everything, a section or one row." },
  { icon: IMic, text: "Blurs by itself during a call." },
];

type SectionId = "today" | "tasks" | "accounts";
type Row = { id: string; node: React.ReactNode };

const SECTIONS: { id: SectionId; title: string; rows: Row[] }[] = [
  {
    id: "today",
    title: "Today",
    rows: [
      { id: "design", node: <Event color="#9b8cf0" title="Design review" time="10:30" /> },
      { id: "halo-call", node: <Event color="#5a9cf0" title="Call with Halo" time="14:00" /> },
    ],
  },
  {
    id: "tasks",
    title: "Tasks",
    rows: [
      { id: "invoice", node: <Task title="Send Northwind invoice" progress={0} right={<span className="text-[11.5px] text-[#F0A283]">Today</span>} /> },
      { id: "logo", node: <Task title="Logo for Halo" progress={1 / 3} right={<span className="rounded-[5px] bg-[#D97757]/15 px-1.5 py-px font-mono text-[10.5px] font-medium text-[#F0A283]">12d</span>} /> },
    ],
  },
  {
    id: "accounts",
    title: "AI accounts",
    rows: [
      {
        id: "alex",
        node: (
          <>
            <span className="min-w-0 flex-1 truncate text-[13px] text-white">alex@northwind.co</span>
            <span className="relative h-[5px] w-[72px] overflow-hidden rounded-full bg-white/10">
              <span className="absolute inset-y-0 left-0 w-[88%] rounded-full bg-[#D97757]" />
            </span>
            <span className="w-8 text-right text-[11.5px] text-white/70 tabular-nums">88%</span>
          </>
        ),
      },
    ],
  },
];

function Event({ color, title, time }: { color: string; title: string; time: string }) {
  return (
    <>
      <span className="h-4 w-[2.5px] shrink-0 rounded-full" style={{ background: color }} />
      <span className="min-w-0 flex-1 truncate text-[13px] text-white">{title}</span>
      <span className="text-[11.5px] text-white/60 tabular-nums">{time}</span>
    </>
  );
}

function Task({ title, progress, right }: { title: string; progress: number; right: React.ReactNode }) {
  return (
    <>
      <Ring progress={progress} done={false} />
      <span className="min-w-0 flex-1 truncate text-[13px] text-white">{title}</span>
      {right}
    </>
  );
}

const Eye = ({ on, label, onClick }: { on: boolean; label: string; onClick: () => void }) => (
  <button
    type="button"
    onClick={onClick}
    aria-pressed={on}
    aria-label={label}
    title={label}
    className={`grid size-6 place-items-center rounded-full transition-colors hover:bg-white/10 hover:text-white ${on ? "text-[#9cc4ff]" : "text-white/50"}`}
  >
    <IEye size={14} off={on} />
  </button>
);

/** Privacy mode on sample rows: the panel blurs as it comes into view, and the row under the pointer comes back. */
export function PrivacyDemo() {
  const ref = useRef<HTMLDivElement>(null);
  const [all, setAll] = useState(false);
  const [hidden, setHidden] = useState<SectionId[]>([]);
  const [peek, setPeek] = useState<string | null>(null);

  // Once, when it is first seen: everything blurs, then one row shows itself for a moment.
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    let timers: number[] = [];
    const io = new IntersectionObserver(
      ([e]) => {
        if (!e.isIntersecting) return;
        io.disconnect();
        timers = [
          window.setTimeout(() => setAll(true), 450),
          window.setTimeout(() => setPeek((p) => p ?? "logo"), 1500),
          window.setTimeout(() => setPeek((p) => (p === "logo" ? null : p)), 3000),
        ];
      },
      { threshold: 0.6 },
    );
    io.observe(el);
    return () => {
      io.disconnect();
      timers.forEach(clearTimeout);
    };
  }, []);

  const toggle = (id: SectionId) => setHidden((h) => (h.includes(id) ? h.filter((x) => x !== id) : [...h, id]));

  return (
    <div ref={ref} role="group" aria-label="Privacy mode, with sample data" className="panel relative mx-auto w-full max-w-[380px] overflow-hidden 3xl:[zoom:1.15] rounded-[24px] px-4 pt-3.5 pb-3 text-left shadow-[0_40px_90px_-30px_rgba(0,0,0,.8)]"
      style={{ fontFamily: "-apple-system, \"SF Pro Text\", BlinkMacSystemFont, system-ui, sans-serif" }}
    >
      <div aria-hidden className="grain absolute inset-0" />
      <div className="relative">
        <div className="flex items-center justify-between px-2 pb-2">
          <p className="text-[12px] font-semibold text-white">
            Thursday <span className="font-normal text-white/55">Dec 31</span>
          </p>
          <Eye on={all} label="Blur everything" onClick={() => setAll((a) => !a)} />
        </div>
        {SECTIONS.map((sec) => (
          <div key={sec.id} className="pt-1.5 pb-2">
            <div className="flex items-center justify-between px-2">
              <h3 className="text-[11.5px] font-medium text-white/65">{sec.title}</h3>
              <Eye on={hidden.includes(sec.id)} label={`Blur ${sec.title}`} onClick={() => toggle(sec.id)} />
            </div>
            {sec.rows.map((row) => {
              const blur = (all || hidden.includes(sec.id)) && peek !== row.id;
              return (
                <div
                  key={row.id}
                  onPointerEnter={(e) => e.pointerType === "mouse" && setPeek(row.id)}
                  onPointerLeave={(e) => e.pointerType === "mouse" && setPeek((p) => (p === row.id ? null : p))}
                  onClick={() => setPeek((p) => (p === row.id ? null : row.id))}
                  className="rounded-[10px] px-2 py-[7px] transition-colors hover:bg-white/[.045]"
                >
                  <div
                    className="flex items-center gap-2.5 transition-[filter,opacity] duration-300 ease-out"
                    style={{ filter: blur ? "blur(6px)" : "none", opacity: blur ? 0.8 : 1 }}
                  >
                    {row.node}
                  </div>
                </div>
              );
            })}
          </div>
        ))}
      </div>
    </div>
  );
}

export function Private() {
  return (
    <section id="private" aria-labelledby="private-title" className="relative scroll-mt-[var(--menubar-h)] overflow-hidden bg-ink px-5 pt-12 pb-24 sm:px-10 sm:pt-16 sm:pb-32">
      <div
        aria-hidden
        className="absolute inset-0"
        style={{ background: "radial-gradient(40% 50% at 70% 50%, rgba(66,133,214,.16), transparent 70%), radial-gradient(30% 40% at 20% 60%, rgba(155,140,240,.06), transparent 70%)" }}
      />
      <div className="relative mx-auto grid max-w-[1080px] items-center gap-14 md:grid-cols-2 md:gap-10 3xl:max-w-[1280px]">
        <div className="text-center md:text-left">
          <h2 id="private-title" className="text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px] 3xl:text-[60px]">
            Private <span className="text-white/55">by design.</span>
          </h2>
          <ul className="mx-auto mt-9 inline-grid gap-4 text-left md:mt-10">
            {LINES.map((l) => (
              <li key={l.text} className="flex items-center gap-3.5 text-[16.5px] text-white/85 3xl:text-[18px]">
                <l.icon size={17} className="shrink-0 text-[#9cc4ff]" />
                {l.text}
              </li>
            ))}
          </ul>
        </div>
        <PrivacyDemo />
      </div>
    </section>
  );
}
