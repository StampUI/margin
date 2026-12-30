"use client";

import { useEffect, useId, useRef, useState } from "react";
import { AnimatePresence, motion } from "motion/react";
import { IArrowUp, IFolder, ILock, ProviderMark } from "./icons";

const FOLDERS = ["northwind-web", "halo-brand", "margin"];
const ACCOUNTS = [
  { label: "Auto", hint: "Codex, most quota left", provider: "codex" as const },
  { label: "Claude", hint: "alex@northwind.co", provider: "claude" as const },
  { label: "Codex", hint: "alex@northwind.co", provider: "codex" as const },
];
const ACCESS = ["Read", "Edit", "Full"] as const;

const SCRIPT: { at: number; text: string }[] = [
  { at: 0, text: "Thinking" },
  { at: 1100, text: "Reading cart.ts" },
  { at: 2000, text: "Running npm test" },
  { at: 3300, text: "Editing cart.ts" },
  { at: 4300, text: "Running npm test" },
];
const DONE_AT = 5600;

export function Composer({ autoplay = false }: { autoplay?: boolean }) {
  const [prompt, setPrompt] = useState("Fix the failing cart test");
  const [folder, setFolder] = useState(0);
  const [account, setAccount] = useState(0);
  const [access, setAccess] = useState<(typeof ACCESS)[number]>("Edit");
  const [status, setStatus] = useState<string | null>(null);
  const [answer, setAnswer] = useState<string | null>(null);
  const timers = useRef<number[]>([]);
  const inputId = useId();
  const played = useRef(false);

  const run = () => {
    timers.current.forEach(clearTimeout);
    setAnswer(null);
    const job = prompt.trim() || "Fix the failing cart test";
    timers.current = SCRIPT.map((s) => window.setTimeout(() => setStatus(s.text), s.at));
    timers.current.push(
      window.setTimeout(() => {
        setStatus(null);
        setAnswer(
          /test|cart|fix/i.test(job)
            ? "Fixed the rounding in cartTotal. It summed prices before applying the discount. All 14 tests pass."
            : "Done. I kept the change small and ran the tests. Everything passes.",
        );
      }, DONE_AT),
    );
  };

  useEffect(() => {
    if (autoplay && !played.current) {
      played.current = true;
      run();
    }
  }, [autoplay]);
  useEffect(() => () => timers.current.forEach(clearTimeout), []);

  const acc = ACCOUNTS[account];
  const busy = status !== null;

  return (
    <div className="relative">
      <AnimatePresence mode="wait">
        {(status || answer) && (
          <motion.div
            key={answer ? "answer" : "status"}
            initial={{ opacity: 0, y: 4 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.18 }}
            className="mb-2 px-1"
            aria-live="polite"
          >
            {answer ? (
              <p className="text-[12.5px] leading-[1.45] text-[#d6d8dc]">
                <span className="mr-1.5 inline-block align-[-3px]">
                  <ProviderMark provider={acc.provider} size={14} />
                </span>
                {answer}
              </p>
            ) : (
              <p className="flex items-center gap-2 text-[12.5px] text-[#d6d8dc]">
                <span className="relative flex size-2">
                  <span className="absolute inset-0 rounded-full bg-[#5BB98B]" style={{ animation: "hint-pulse 1.2s ease-out infinite" }} />
                  <span className="relative size-2 rounded-full bg-[#5BB98B]" />
                </span>
                <motion.span key={status} initial={{ opacity: 0 }} animate={{ opacity: 1 }} style={{ animation: "shimmer 1.6s ease-in-out infinite" }}>
                  {status}
                </motion.span>
              </p>
            )}
          </motion.div>
        )}
      </AnimatePresence>
      <form
        onSubmit={(e) => {
          e.preventDefault();
          if (!busy) run();
        }}
        className="rounded-[14px] bg-white/[.07] p-2 transition-colors focus-within:bg-white/[.1]"
      >
        <label htmlFor={inputId} className="sr-only">
          A small job for your agent
        </label>
        <input
          id={inputId}
          value={prompt}
          onChange={(e) => setPrompt(e.target.value)}
          placeholder="Give it a small job"
          autoComplete="off"
          spellCheck={false}
          className="w-full bg-transparent px-1 pt-0.5 pb-2 text-[13px] text-white placeholder:text-[#7d8088] focus:outline-none"
        />
        <div className="flex items-center gap-1">
          <Chip onClick={() => setFolder((f) => (f + 1) % FOLDERS.length)} label={`Folder: ${FOLDERS[folder]}. Change folder`}>
            <IFolder size={12} /> <span className="max-w-[86px] truncate">{FOLDERS[folder]}</span>
          </Chip>
          <Chip onClick={() => setAccount((a) => (a + 1) % ACCOUNTS.length)} label={`Account: ${acc.label}, ${acc.hint}. Change account`}>
            <ProviderMark provider={acc.provider} size={12} /> {acc.label}
          </Chip>
          <Chip onClick={() => setAccess((x) => ACCESS[(ACCESS.indexOf(x) + 1) % ACCESS.length])} label={`Access: ${access}. Change access`}>
            <ILock size={12} /> {access}
          </Chip>
          <button
            type="submit"
            aria-disabled={busy}
            aria-label={busy ? "Running" : "Run"}
            className={`ml-auto grid size-[26px] place-items-center rounded-full bg-white text-black transition-opacity ${busy ? "opacity-40" : ""}`}
          >
            <IArrowUp size={13} strokeWidth={2} />
          </button>
        </div>
      </form>
    </div>
  );
}

function Chip({ children, onClick, label }: { children: React.ReactNode; onClick: () => void; label: string }) {
  return (
    <button
      type="button"
      onClick={onClick}
      aria-label={label}
      className="flex h-[24px] items-center gap-1 rounded-full bg-white/[.08] px-2 text-[11px] font-medium text-[#c9cbd0] hover:bg-white/[.1] hover:text-white"
    >
      {children}
    </button>
  );
}
