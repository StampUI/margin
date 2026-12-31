"use client";

import { KEYS, SHORTCUTS, type Shortcut } from "@/lib/features";
import { Caps, KeyLight } from "./Keys";
import { ParkScene } from "./ParkScene";
import { PrivacyDemo } from "./Private";
import { Accounts, Activity, Today } from "./panel/Sections";
import { PanelProvider } from "./panel/state";
import { Tasks } from "./panel/Tasks";

const Glass = ({ title, children }: { title: string; children: React.ReactNode }) => (
  <div role="group" aria-label={`${title}, with sample data`} className="panel relative overflow-hidden rounded-[24px] px-5 pt-4 pb-4 [font-family:-apple-system,'SF_Pro_Text',BlinkMacSystemFont,system-ui,sans-serif]">
    <div aria-hidden className="grain absolute inset-0" />
    <div className="relative">
      <p className="mb-1.5 text-[11.5px] font-medium text-white/65">{title}</p>
      {children}
    </div>
  </div>
);

/** The menu bar mark with its ring, as Mark.swift draws it. */
function Ring({ at, text }: { at: number; text: string }) {
  const c = 2 * Math.PI * 8.1;
  return (
    <li className="flex flex-col items-center gap-2.5">
      <svg width="40" height="40" viewBox="0 0 18 18" aria-hidden>
        <path d="M10.15 2.71 A6.6 6.6 0 1 0 10.15 15.29 Z" transform="translate(-.85 0)" fill="#fff" />
        <path d="M11 2.71 A6.6 6.6 0 0 1 11 15.29 Z" transform="translate(.85 0)" fill="#fff" fillOpacity=".5" />
        {at > 0 && <circle cx="9" cy="9" r="8.1" fill="none" stroke={at >= 1 ? "#5bd08f" : "#fff"} strokeWidth=".8" strokeLinecap="round" strokeDasharray={`${(c * at).toFixed(2)} ${c.toFixed(2)}`} transform="rotate(-90 9 9)" />}
      </svg>
      <span className="text-[12px] text-white/60">{text}</span>
    </li>
  );
}

/** Live parts of the panel, only where they say more than the words next to them. */
const PIECES: Record<string, React.ReactNode> = {
  capture: <Glass title="Tasks"><Tasks limit={5} /></Glass>,
  today: (
    <div className="space-y-6">
      <Glass title="Today"><Today /></Glass>
      <ul className="flex justify-between px-7" aria-label="The meeting ring around the menu bar icon">
        <Ring at={0} text="Before" />
        <Ring at={0.35} text="10 min" />
        <Ring at={0.8} text="3 min" />
        <Ring at={1} text="It starts" />
      </ul>
    </div>
  ),
  agents: <Glass title="AI accounts"><Accounts /></Glass>,
  privacy: <PrivacyDemo />,
  focus: <Glass title="Activity"><Activity /></Glass>,
};

export function Piece({ id }: { id: string }) {
  return <PanelProvider>{PIECES[id]}</PanelProvider>;
}
export function ParkPiece() {
  return (
    <PanelProvider>
      <ParkScene />
    </PanelProvider>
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

export function ShortcutList() {
  return (
    <KeyLight className="space-y-12">
      <List title="In any app" list={SHORTCUTS.filter((s) => s.global)} />
      <List title="In the open panel" list={SHORTCUTS.filter((s) => !s.global)} />
    </KeyLight>
  );
}
