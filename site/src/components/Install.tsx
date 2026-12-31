"use client";

import { useState } from "react";
import { site } from "@/config";
import { ICopy } from "./panel/icons";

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
    <section id="source" aria-labelledby="source-title" className="relative scroll-mt-[var(--menubar-h)] overflow-hidden bg-ink px-5 pt-20 pb-6 sm:px-10 sm:pt-28 sm:pb-8">
      <div className="relative mx-auto flex max-w-[760px] flex-col items-center text-center">
        <h2 id="source-title" className="text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px]">
          Open source. <span className="text-white/55">MIT licensed.</span>
        </h2>
        <p className="mt-5 max-w-[520px] text-[16px] leading-[1.6] text-white/75">
          Margin is Swift and SwiftUI. Read the code, change it, build it yourself. The download is the same code, signed and notarized by Apple.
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
        <p className="mt-4 text-[13.5px] text-white/60">To build it you need macOS 14 or later and Xcode 16 or later.</p>
      </div>
    </section>
  );
}
