"use client";

import { useEffect, useState } from "react";
import { motion, useReducedMotion } from "motion/react";
import { Mark } from "../Mark";
import { preview } from "@/lib/wallpapers";
import { Panel } from "../panel/Panel";

/** Dock icons, drawn here: a back colour and a glyph on a 24 unit grid. */
const DOCK: { bg: string; on?: boolean; art: React.ReactNode }[] = [
  { bg: "linear-gradient(#6cc4ff,#1a7df0)", on: true, art: <path d="M7 9v2M17 9v2M6.500 15.500c3.200 2.600 7.800 2.600 11 0M12.500 6.500c-1.500 2-1.700 4-1.600 6h1.800" stroke="#fff" /> },
  { bg: "linear-gradient(#fdfdfd,#dfe6ee)", art: <><circle cx="12" cy="12" r="8.500" fill="#2f8df5" stroke="none" /><path d="M16.500 7.500l-3 6-6 3 3-6z" fill="#fff" stroke="none" /><path d="M13.500 13.500l3-6-6 3z" fill="#ff5a4e" stroke="none" /></> },
  { bg: "linear-gradient(#5fd0ff,#1f82f4)", art: <><rect x="4.500" y="7" width="15" height="10.500" rx="2.200" fill="#fff" stroke="none" /><path d="M5.500 8.500l6.500 4.800 6.500-4.800" stroke="#3a93f5" /></> },
  { bg: "#fff", art: <><path d="M8.500 6.500h7" stroke="#ff4d42" strokeWidth="2.400" /><text x="12" y="18" textAnchor="middle" fontSize="10" fontWeight="500" fill="#22252b" stroke="none">31</text></> },
  { bg: "linear-gradient(#ffd84d 0 26%,#fffdf5 26%)", art: <path d="M7 11.500h10M7 14.500h10M7 17.500h6" stroke="#c9c4b4" strokeWidth="1.200" /> },
  { bg: "#fff", art: <><path d="M10.500 8h7M10.500 12.500h7M10.500 17h7" stroke="#c3c8d0" strokeWidth="1.300" /><circle cx="6.800" cy="8" r="1.500" fill="#3b8cff" stroke="none" /><circle cx="6.800" cy="12.500" r="1.500" fill="#ff5a4e" stroke="none" /><circle cx="6.800" cy="17" r="1.500" fill="#ff9f2e" stroke="none" /></> },
  { bg: "linear-gradient(#3a3d44,#15171b)", on: true, art: <path d="M6 8l3.500 3.500L6 15M11.500 15.500h5" stroke="#e8edf5" /> },
  { bg: "linear-gradient(#8a7bff,#4a3fd6)", on: true, art: <path d="M9 7.500L4.800 12 9 16.500M15 7.500l4.200 4.500L15 16.500" stroke="#fff" /> },
  { bg: "linear-gradient(#ff6a7d,#f02a52)", art: <path d="M9.500 16.500V7.800l7-1.500v8.700M9.500 16.500a1.900 1.900 0 1 1-1.900-1.800c1 0 1.900.700 1.900 1.800zM16.500 15a1.900 1.900 0 1 1-1.900-1.800c1 0 1.900.700 1.900 1.800z" stroke="#fff" fill="#fff" strokeWidth="1.200" /> },
];

const Lights = () => (
  <span className="flex gap-2" aria-hidden>
    {["#ff5f57", "#febc2e", "#28c840"].map((c) => <span key={c} className="size-3 rounded-full" style={{ background: c }} />)}
  </span>
);

/** A working desktop for the laptop: the clock opens and closes Margin, as on a real Mac. */
export function MacScreen({ awake, wallpaper }: { awake: boolean; wallpaper: string }) {
  const [open, setOpen] = useState(false);
  const [now, setNow] = useState<Date | null>(null);
  const [apple, setApple] = useState(false);
  const reduce = useReducedMotion();

  useEffect(() => {
    const tick = () => setNow(new Date());
    tick();
    setApple(/Mac|iPhone|iPad/.test(navigator.userAgent));
    const id = setInterval(tick, 10_000);
    return () => clearInterval(id);
  }, []);
  // The panel comes in once the lid is up.
  useEffect(() => {
    if (!awake) return;
    const id = setTimeout(() => setOpen(true), 500);
    return () => clearTimeout(id);
  }, [awake]);

  const clock = now ? `${now.toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric" }).replace(",", "")}  ${now.toLocaleTimeString("en-US", { hour: "numeric", minute: "2-digit" })}` : "";
  return (
    <>
      <div key={wallpaper} aria-hidden className="mac-wall absolute inset-0" style={{ backgroundImage: `url(${preview(wallpaper)})` }} />
      <div className="absolute inset-x-0 top-0 z-20 flex h-[31px] items-center gap-5 bg-[rgba(10,30,64,.16)] pr-2 pl-5 text-[13px]" onClick={(e) => e.target === e.currentTarget && setOpen(false)}>
        {apple ? <span className="text-[16px]">{"\uF8FF"}</span> : <Mark size={14} />}
        <span className="font-bold">Code</span>
        {["File", "Edit", "View", "Window", "Help"].map((m) => <span key={m}>{m}</span>)}
        <span className="flex-1" />
        <Mark size={15} />
        <svg width="25" height="12" viewBox="0 0 25 12" aria-hidden><rect x=".5" y=".5" width="21" height="11" rx="3.200" fill="none" stroke="#fff" strokeOpacity=".5" /><rect x="2" y="2" width="15" height="8" rx="1.900" fill="#fff" /><path d="M23 4v4c.9-.3 1.500-1.100 1.500-2S23.900 4.300 23 4z" fill="#fff" fillOpacity=".5" /></svg>
        <svg width="17" height="12" viewBox="0 0 17 12" fill="none" stroke="#fff" strokeWidth="1.800" strokeLinecap="round" aria-hidden><path d="M1.500 4.300a10 10 0 0 1 14 0M4.100 7a6.300 6.300 0 0 1 8.800 0" /><circle cx="8.500" cy="10" r=".9" fill="#fff" /></svg>
        <button type="button" onClick={() => setOpen((o) => !o)} aria-expanded={open} aria-label={`${clock}. ${open ? "Close" : "Open"} Margin on the laptop`} className={`-ml-2 h-6 rounded-full px-2.5 whitespace-pre tabular-nums ${open ? "bg-white/25" : "hover:bg-white/15"}`}>
          {clock}
        </button>
      </div>

      <div aria-hidden className="absolute top-[92px] left-[70px] w-[372px] rounded-[14px] bg-[#fbfaf6] text-[#26282d] shadow-[0_30px_70px_-14px_rgba(0,14,46,.55),0_0_0_.5px_rgba(0,0,0,.2)]">
        <div className="flex h-11 items-center gap-4 px-4"><Lights /><span className="text-[13px] font-semibold">Notes</span></div>
        <div className="px-6 pt-1 pb-8 text-[13.5px] leading-[23px]">
          <p className="mb-1 text-[21px] font-bold tracking-[-0.02em]">Halo, kickoff</p>
          <p>Three directions for the logo</p><p>Calm, a little warm, no gradients</p><p>First round by Friday</p>
          <p className="mt-3 font-semibold">Ask Ada</p><p>Who signs off on the wordmark?</p><p>Can we reuse the old icon set?</p>
        </div>
      </div>

      <div aria-hidden className="absolute top-[150px] left-[232px] h-[520px] w-[604px] overflow-hidden rounded-[14px] bg-[#14171d] text-[13px] text-[#c9ced7] shadow-[0_40px_90px_-14px_rgba(0,10,36,.75),0_0_0_.5px_rgba(255,255,255,.18)]">
        <div className="flex h-11 items-center gap-4 border-b border-white/[.06] px-4"><Lights /><span className="font-semibold text-white">Checkout rewrite</span><span className="text-white/45">halo-shop</span></div>
        <div className="space-y-4 p-6 leading-[20px]">
          <p className="ml-auto w-fit rounded-[14px] bg-[#262c36] px-3.5 py-2 text-white">Move the discount before tax and add a test</p>
          <p>I moved the discount into <b className="font-semibold text-white">cartTotal</b> and covered the rounding case.</p>
          <pre className="rounded-[10px] bg-[#0d1015] px-4 py-3 font-mono text-[11.5px] leading-[19px] text-[#9aa3b2]"><span className="text-[#a89cf7]">export function</span>{" cartTotal(items, discount) {\n"}<span className="text-[#eb8766]">{"-  const total = round(sum(items) * TAX) - discount\n"}</span><span className="text-[#6bcc99]">{"+  const net = sum(items) - discount\n+  const total = round(net * TAX)\n"}</span>{"   return total\n}"}</pre>
          <p><span className="text-[#6bcc99]">14 tests passed.</span> Shall I open the pull request?</p>
        </div>
        <div className="absolute inset-x-4 bottom-4 h-[76px] rounded-[14px] bg-[#1d222b] px-4 py-3 text-white/45 shadow-[0_0_0_1px_rgba(255,255,255,.07)]">Ask for a change</div>
      </div>

      <div className="dock" aria-hidden>
        {DOCK.map((d, i) => (
          <i key={i} data-on={d.on} style={{ background: d.bg }}><svg width="38" height="38" viewBox="0 0 24 24" fill="none" strokeWidth="1.700" strokeLinecap="round" strokeLinejoin="round">{d.art}</svg></i>
        ))}
      </div>

      <motion.div inert={!open} className="absolute top-[31px] right-0 bottom-0 z-10 w-[362px]" initial={false} animate={{ x: open ? 0 : 440 }} transition={reduce ? { duration: 0 } : { type: "spring", stiffness: 230, damping: 30 }}>
        <Panel className="h-full" />
      </motion.div>
    </>
  );
}
