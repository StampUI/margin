import { KEYS, PARK, SHORTCUTS, type Shortcut } from "@/lib/features";
import { Caps } from "./Keys";
import { IPlus, ProviderMark } from "./panel/icons";
import { Ring } from "./panel/Tasks";
import { Play } from "./Play";

/**
 * The pictures on /features. Each shows one thing, larger than life, with two or three rows and nothing else.
 * They are pictures, not controls: one label each for screen readers, and all motion is in globals.css.
 */

const at = (i: number, more?: Record<string, string | number>) => ({ "--i": i, ...more }) as React.CSSProperties;

const Cursor = () => (
  <span className="scene-cursor">
    <svg width="30" height="39" viewBox="0 0 26 34" style={{ transformOrigin: "2px 2px", display: "block" }}>
      <path d="M2 1.6v24.2l5.9-5.5 3.7 8.9 4.6-1.9-3.7-8.8h8.2z" fill="#0b0c0e" stroke="#fff" strokeWidth="1.8" strokeLinejoin="round" />
    </svg>
  </span>
);

const Open = (
  <div className="s-open">
    <div className="s-open-screen">
      <div className="s-open-wall" />
      <div className="s-open-bar">
        <svg width="24" height="17" viewBox="0 0 17 12" fill="none" stroke="#fff" strokeWidth="1.6" strokeLinecap="round"><path d="M1.500 4.300a10 10 0 0 1 14 0M4.100 7a6.300 6.300 0 0 1 8.800 0" /><circle cx="8.500" cy="10" r=".9" fill="#fff" /></svg>
        <span className="s-open-clock"><span>Thu 9:41</span></span>
      </div>
      <div className="s-open-panel">
        <div className="scene-row" style={at(0)}><Ring progress={0} done={false} size={24} /><b>Send the invoice</b><small>Today</small></div>
        <div className="scene-row" style={at(1)}><span className="scene-bar" style={{ marginInline: 10 }} /><b>Call with Halo</b><small>14:00</small></div>
        <div className="scene-row" style={at(2)}><ProviderMark provider="claude" size={24} /><b>Claude Code</b><small>88% left</small></div>
      </div>
      <Cursor />
    </div>
  </div>
);

const LINE = "Send the invoice ", DAY = "friday";
const letters = (text: string, from = 0) => [...text].map((c, i) => <span key={i} style={at(from + i)}>{c}</span>);

const Type = (
  <div className="s-type">
    <div className="scene-row s-type-line"><IPlus size={22} style={{ opacity: 0.5 }} /><b>{letters(LINE)}<em>{letters(DAY, LINE.length)}</em><i /></b></div>
    <svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round"><path d="M11 4v14M5.500 12.500 11 18l5.500-5.500" /></svg>
    <div className="scene-row scene-glass s-type-task"><Ring progress={0} done={false} size={28} /><b>Send the invoice</b><small className="scene-chip">Fri</small></div>
  </div>
);

const Back = (
  <div className="s-back">
    <div className="scene-row scene-glass s-back-old"><span className="scene-lit" /><Ring progress={0} done={false} size={28} /><b>Logo for Halo</b><small className="scene-chip">12 days</small></div>
    <div className="scene-row scene-glass"><Ring progress={0} done={false} size={24} /><b>Book flights</b></div>
    <div className="scene-row scene-glass"><Ring progress={0} done={false} size={24} /><b>Renew domains</b></div>
  </div>
);

const Day = (
  <div className="s-day">
    <div className="scene-row" data-dim style={at(0)}><span className="scene-bar" style={{ background: "#9b8cf0" }} /><b>Design review</b><small>10:30</small></div>
    <div className="scene-row scene-glass s-day-next" style={at(1)}>
      <span className="scene-bar" /><b>Call with Halo</b><small>in 5 min</small>
      <span className="s-day-join">Join<Cursor /></span>
    </div>
    <div className="scene-row" data-dim style={at(2)}><span className="scene-bar" style={{ background: "#5bb98b" }} /><b>Weekly review</b><small>16:00</small></div>
  </div>
);

const Left = ({ i, provider, name, v, c }: { i: number; provider: "claude" | "codex"; name: string; v: number; c: string }) => (
  <div className="scene-row scene-glass s-ai-left">
    <ProviderMark provider={provider} size={28} />
    <b>{name}</b>
    <span className="s-ai-meter"><i style={at(i, { "--v": v, "--c": c })} /></span>
    <small>{Math.round(v * 100)}% left</small>
  </div>
);

const Ai = (
  <div className="s-ai">
    <div className="scene-row scene-glass s-ai-ask"><span className="scene-lit" /><ProviderMark provider="claude" size={28} /><b>halo-shop</b><small>needs your answer</small></div>
    <Left i={0} provider="claude" name="Claude Code" v={0.88} c="#d97757" />
    <Left i={1} provider="codex" name="Codex" v={0.32} c="#5bb98b" />
  </div>
);

const WORDS = "Make the page calmer and";
const Park = (
  <div className="s-park">
    <div className="s-park-field"><p>{WORDS}</p><i /></div>
    <Caps keys={PARK} big />
    <div className="scene-row scene-glass s-park-row"><b>{WORDS}</b><small>parked</small></div>
    <span className="s-park-fly">{WORDS}</span>
  </div>
);

const rows = (
  <>
    <div className="scene-row"><Ring progress={0} done={false} size={24} /><b>Send the invoice</b><small>Today</small></div>
    <div className="scene-row"><span className="scene-bar" style={{ marginInline: 10 }} /><b>Call with Halo</b><small>14:00</small></div>
    <div className="scene-row"><ProviderMark provider="claude" size={24} /><b>Claude Code</b><small>88% left</small></div>
  </>
);
const Blur = (
  <div className="s-blur">
    <div className="s-blur-call">
      <svg width="20" height="20" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round"><rect x="5.600" y="1.600" width="4.800" height="8" rx="2.400" /><path d="M3.400 7.600a4.600 4.600 0 0 0 9.200 0M8 12.200v2.200" /></svg>
      On a call
    </div>
    <div className="s-blur-panel scene-glass">
      <div className="s-blur-sharp">{rows}</div>
      <div className="s-blur-soft">{rows}</div>
    </div>
  </div>
);

const SCENES: Record<string, { node: React.ReactNode; label: string; light?: string }> = {
  open: { node: Open, label: "A click on the menu bar clock opens a panel with a task, a meeting and an AI limit." },
  capture: { node: Type, label: "The line Send the invoice friday becomes a task that is due on Friday." },
  remember: { node: Back, label: "Logo for Halo, untouched for 12 days, is back above two newer tasks.", light: "rgba(255, 110, 70, 0.6)" },
  today: { node: Day, label: "Three events of the day. The next one is a call in 5 minutes, with a Join button." },
  agents: { node: Ai, label: "An agent in halo-shop needs an answer. Claude Code has 88 percent left, Codex 32.", light: "rgba(255, 110, 70, 0.5)" },
  park: { node: Park, label: "Option Shift X moves half-written text out of a field and into Margin.", light: "rgba(112, 96, 240, 0.66)" },
  privacy: { node: Blur, label: "During a call, every row in the panel is blurred." },
};

export function Scene({ id }: { id: string }) {
  const { node, label, light } = SCENES[id];
  return (
    <Play className="scene">
      <div aria-hidden className="scene-light" style={light ? ({ "--light": light } as React.CSSProperties) : undefined} />
      <div role="img" aria-label={label} className="grid justify-items-center [&>*]:w-full">{node}</div>
    </Play>
  );
}

function List({ title, list }: { title: string; list: Shortcut[] }) {
  return (
    <div>
      <h3 className="keylist-title">{title}</h3>
      <dl className="keylist">
        {list.map((s) => (
          <div key={s.text}>
            <dt>
              {s.words && <span>{s.words}</span>}
              {s.keys.map((k) => <Caps key={k.map((x) => KEYS[x][1]).join()} keys={k} />)}
            </dt>
            <dd>{s.text}</dd>
          </div>
        ))}
      </dl>
    </div>
  );
}

export const ShortcutList = () => (
  <div className="space-y-8">
    <List title="In any app" list={SHORTCUTS.filter((s) => s.global)} />
    <List title="In the open panel" list={SHORTCUTS.filter((s) => !s.global)} />
  </div>
);
