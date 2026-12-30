"use client";

import { useState } from "react";
import { site } from "@/config";
import { ICopy, IGitHub } from "./panel/icons";

export function Install() {
  const [copied, setCopied] = useState(false);
  const copy = async () => {
    try {
      await navigator.clipboard.writeText(site.install.join("\n"));
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    } catch {
      setCopied(false);
    }
  };

  return (
    <section id="source" aria-labelledby="source-title" className="relative scroll-mt-[var(--menubar-h)] overflow-hidden bg-ink px-5 pt-20 pb-32 sm:px-10 sm:pt-28 sm:pb-44">
      <div
        aria-hidden
        className="absolute inset-x-0 bottom-0 h-[70%]"
        style={{ background: "radial-gradient(70% 90% at 50% 100%, rgba(44,95,147,.45), rgba(20,48,79,.18) 45%, transparent 75%)" }}
      />
      <div aria-hidden className="grain absolute inset-0" />
      <div className="relative mx-auto flex max-w-[760px] flex-col items-center text-center">
        <h2 id="source-title" className="text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px]">
          Open source. <span className="text-white/55">MIT licensed.</span>
        </h2>
        <p className="mt-5 max-w-[520px] text-[16px] leading-[1.6] text-white/75">
          Margin is Swift and SwiftUI. Read the code, change it, build it yourself. It is not notarized yet, so building from source is the way in for now.
        </p>

        <div className="glass mt-12 w-full overflow-hidden rounded-[18px] text-left">
          <div className="flex items-center justify-between border-b border-white/[.07] py-2 pr-2 pl-4">
            <span className="text-[12px] font-medium text-dim">Terminal</span>
            <button
              type="button"
              onClick={copy}
              className="flex items-center gap-1.5 rounded-full px-2.5 py-1 text-[12px] font-medium text-white/85 hover:bg-white/10 hover:text-white"
            >
              <ICopy size={13} />
              <span aria-live="polite">{copied ? "Copied" : "Copy"}</span>
            </button>
          </div>
          <pre className="no-scrollbar overflow-x-auto px-4 py-4 font-mono text-[13px] leading-[1.9] sm:px-5 sm:text-[13.5px]">
            {site.install.map((l) => (
              <code key={l} className="block whitespace-pre">
                <span className="text-faint select-none">$ </span>
                <span className="text-white">{l}</span>
              </code>
            ))}
          </pre>
        </div>
        <p className="mt-4 text-[13.5px] text-white/60">Needs macOS 14 or later and Xcode with Swift 6.</p>

        <a
          href={site.repo}
          target="_blank"
          rel="noopener noreferrer"
          className="mt-10 flex h-11 items-center gap-2 rounded-full bg-white px-5 text-[14.5px] font-semibold text-[#0a0f16] transition-transform hover:scale-[1.02] active:scale-[.98]"
        >
          <IGitHub size={16} /> View on GitHub
        </a>
      </div>
    </section>
  );
}
