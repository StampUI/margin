"use client";

import { useState } from "react";
import { site } from "@/config";
import { ICopy, IGitHub } from "./panel/icons";

const BREW = "brew install --cask stampui/tap/margin";

function CopyBox({ lines, label, note }: { lines: readonly string[]; label: string; note: string }) {
  const [copied, setCopied] = useState(false);
  const copy = async () => {
    try {
      await navigator.clipboard.writeText(lines.join("\n"));
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    } catch {
      setCopied(false);
    }
  };
  return (
    <div className="mt-8 flex w-full flex-col items-center">
      <p className="text-[14px] text-white/60">{note}</p>
      <button type="button" onClick={copy} aria-label={label} className="source-copy group" style={{ marginTop: 10 }}>
        <code>
          {lines.map((l) => (
            <span key={l}>{l}</span>
          ))}
        </code>
        <span className="flex items-center gap-1.5 font-sans text-[13px] text-white/60 group-hover:text-white" aria-live="polite">
          <ICopy size={14} /> {copied ? "Copied" : "Copy"}
        </span>
      </button>
    </div>
  );
}

export function Install() {
  return (
    <section id="source" aria-labelledby="source-title" className="relative flex min-h-[88svh] scroll-mt-0 items-center overflow-hidden bg-ink px-5 py-20 sm:px-10">
      <div aria-hidden className="absolute inset-0 bg-[radial-gradient(42%_38%_at_50%_52%,rgba(66,133,214,.13),transparent)]" />
      <div className="relative mx-auto flex w-full max-w-[760px] flex-col items-center text-center">
        <h2 id="source-title" className="text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px]">
          Open source. <span className="inline-block text-white/55">MIT licensed.</span>
        </h2>
        <p className="mt-5 max-w-[520px] text-[17px] leading-[1.6] text-balance text-white/75">Read the code, change it, make it yours.</p>
        <a
          href={site.repo}
          target="_blank"
          rel="noopener noreferrer"
          className="frost mt-8 flex h-12 items-center gap-2.5 rounded-full px-6 text-[15px] font-semibold text-white transition-transform hover:scale-[1.02] active:scale-[.98]"
        >
          <IGitHub size={18} /> View on GitHub
        </a>
        <CopyBox lines={[BREW]} label="Copy the Homebrew command that installs Margin" note="Install with Homebrew" />
        <CopyBox lines={site.install} label="Copy the three commands that build Margin" note="Or build it yourself" />
      </div>
    </section>
  );
}
