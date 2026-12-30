import { ICloudOff, IHome, IKey } from "./panel/icons";

const FACTS = [
  {
    icon: ICloudOff,
    title: "No account, no server.",
    body: "No sign in, no analytics, no telemetry. Margin itself sends nothing anywhere.",
  },
  {
    icon: IKey,
    title: "Never reads a token.",
    body: "Quota comes from asking each vendor's own CLI. Margin does not open a token or a credential.",
  },
  {
    icon: IHome,
    title: "Your data is a folder.",
    body: "Plain JSON you can read, back up or delete.",
    path: "~/Library/Application Support/Margin",
  },
];

const Node = ({ className }: { className: string }) => <span aria-hidden className={`absolute size-[5px] bg-white/45 ${className}`} />;

export function Private() {
  return (
    <section id="private" aria-labelledby="private-title" className="relative scroll-mt-[var(--menubar-h)] bg-ink px-5 py-28 sm:px-10 sm:py-40">
      <div
        aria-hidden
        className="absolute inset-0"
        style={{ background: "radial-gradient(50% 45% at 20% 60%, rgba(91,185,139,.07), transparent 70%), radial-gradient(45% 40% at 85% 40%, rgba(155,140,240,.08), transparent 70%)" }}
      />
      <div className="relative mx-auto max-w-[1180px]">
        <span aria-hidden className="absolute -inset-y-28 left-0 hidden w-px bg-gradient-to-b from-transparent via-white/10 to-transparent sm:-inset-y-40 md:block" />
        <span aria-hidden className="absolute -inset-y-28 right-0 hidden w-px bg-gradient-to-b from-transparent via-white/10 to-transparent sm:-inset-y-40 md:block" />
        <div className="grid gap-6 pb-14 md:grid-cols-[1fr_1fr] md:items-end">
          <h2 id="private-title" className="text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px]">
            Private <span className="text-white/55">by design.</span>
          </h2>
          <p className="max-w-[440px] text-[15.5px] leading-[1.6] text-white/70 md:justify-self-end">
            Accessibility is only used to take over the clock click. Calendars, Reminders and Notifications are optional. Hover and the shortcut need no permission at all.
          </p>
        </div>
        <div className="relative border-y border-white/10">
          <Node className="-top-[3px] -left-[3px]" />
          <Node className="-top-[3px] -right-[3px]" />
          <Node className="-bottom-[3px] -left-[3px]" />
          <Node className="-right-[3px] -bottom-[3px]" />
          <div className="grid md:grid-cols-3">
            {FACTS.map((f, i) => (
              <div key={f.title} className={`relative px-1 py-10 sm:px-8 sm:py-14 ${i > 0 ? "border-t border-white/10 md:border-t-0 md:border-l" : ""}`}>
                {i > 0 && (
                  <>
                    <Node className="-top-[3px] -left-[3px] hidden md:block" />
                    <Node className="-bottom-[3px] -left-[3px] hidden md:block" />
                  </>
                )}
                <f.icon size={18} className="text-white/80" />
                <h3 className="mt-6 text-[19px] font-medium tracking-[-0.01em]">{f.title}</h3>
                <p className="mt-2 max-w-[320px] text-[15px] leading-[1.6] text-white/70">{f.body}</p>
                {f.path && <p className="mt-3 font-mono text-[12.5px] break-all text-white/85">{f.path}</p>}
              </div>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
