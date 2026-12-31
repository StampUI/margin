type P = React.SVGProps<SVGSVGElement> & { size?: number };

const base = (size = 14, p: P) => ({
  width: size,
  height: size,
  viewBox: "0 0 16 16",
  fill: "none",
  stroke: "currentColor",
  strokeWidth: 1.4,
  strokeLinecap: "round" as const,
  strokeLinejoin: "round" as const,
  "aria-hidden": true,
  ...p,
});

export const ICalendar = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <rect x="2.5" y="3.5" width="11" height="10" rx="2" />
    <path d="M2.5 6.5h11M5.5 2v3M10.5 2v3" />
  </svg>
);
export const ICheck = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <rect x="2.5" y="2.5" width="11" height="11" rx="2.5" />
    <path d="M5.5 8.2l1.8 1.8 3.4-3.8" />
  </svg>
);
export const IChevron = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <path d="M6 4l4 4-4 4" />
  </svg>
);
export const ITimer = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <circle cx="8" cy="9" r="5" />
    <path d="M8 6.5V9l1.5 1.2M6.5 2h3" />
  </svg>
);
export const IVideo = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <rect x="1.5" y="4" width="9" height="8" rx="2" />
    <path d="M10.5 7l4-2v6l-4-2" />
  </svg>
);
export const IBell = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <circle cx="8" cy="8" r="5.5" />
    <path d="M8 5v3l2 1.2" />
  </svg>
);
export const IFolder = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <path d="M2 4.5c0-.6.4-1 1-1h3l1.5 1.5H13c.6 0 1 .4 1 1V12c0 .6-.4 1-1 1H3c-.6 0-1-.4-1-1z" />
  </svg>
);
export const ILock = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <rect x="3" y="7" width="10" height="7" rx="2" />
    <path d="M5.5 7V5a2.5 2.5 0 015 0v2" />
  </svg>
);
export const IArrowUp = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <path d="M8 13V3M4 7l4-4 4 4" />
  </svg>
);
export const IPlus = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <path d="M8 3v10M3 8h10" />
  </svg>
);
export const IClose = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <path d="M4 4l8 8M12 4l-8 8" />
  </svg>
);
export const ICopy = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <rect x="5.5" y="5.5" width="8" height="8" rx="2" />
    <path d="M10.5 3.5v-.5a1 1 0 00-1-1h-6a1 1 0 00-1 1v6a1 1 0 001 1h.5" />
  </svg>
);
export const IArrowRight = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <path d="M3 8h10M9 4l4 4-4 4" />
  </svg>
);
export const IKey = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <circle cx="5.5" cy="10.5" r="3" />
    <path d="M7.7 8.3L13.5 2.5M11 5l1.8 1.8" />
  </svg>
);
export const IHome = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <path d="M2.5 7.5L8 3l5.5 4.5V13a1 1 0 01-1 1h-9a1 1 0 01-1-1z" />
  </svg>
);
export const ICloudOff = ({ size, ...p }: P) => (
  <svg {...base(size, p)}>
    <path d="M4.5 12.5h7a2.5 2.5 0 00.4-5A4 4 0 004.3 6.6a3 3 0 00.2 5.9zM2.5 2.5l11 11" />
  </svg>
);

export const IDownload = ({ size = 16, ...p }: P) => (
  <svg width={size} height={size} viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden {...p}>
    <path d="M8 2.5v7.2M4.9 6.9 8 10l3.100-3.100M3 13.200h10" />
  </svg>
);
export const IGitHub = ({ size = 16, ...p }: P) => (
  <svg width={size} height={size} viewBox="0 0 16 16" fill="currentColor" aria-hidden {...p}>
    <path d="M8 .2a8 8 0 00-2.5 15.6c.4 0 .5-.2.5-.4v-1.5c-2.2.5-2.7-1-2.7-1-.4-.9-.9-1.2-.9-1.2-.7-.5.1-.5.1-.5.8.1 1.2.8 1.2.8.7 1.3 1.9.9 2.4.7 0-.5.3-.9.5-1.1-1.8-.2-3.6-.9-3.6-4 0-.9.3-1.6.8-2.1-.1-.2-.4-1 .1-2.1 0 0 .7-.2 2.2.8a7.6 7.6 0 014 0c1.5-1 2.2-.8 2.2-.8.5 1.1.2 1.9.1 2.1.5.6.8 1.3.8 2.1 0 3.1-1.9 3.8-3.6 4 .3.3.6.8.6 1.5v2.2c0 .2.1.5.6.4A8 8 0 008 .2z" />
  </svg>
);

/** Rounded, because the last digits of cos and sin differ between Node and the browser. */
const at = (v: number) => (10 + v).toFixed(3);

/** Provider marks: simple geometric glyphs in each provider's accent. */
export const ProviderMark = ({ provider, size = 18 }: { provider: "claude" | "codex" | "antigravity"; size?: number }) => {
  if (provider === "claude")
    return (
      <svg width={size} height={size} viewBox="0 0 20 20" aria-hidden>
        <g stroke="#D97757" strokeWidth="2.1" strokeLinecap="round">
          {Array.from({ length: 10 }, (_, i) => {
            const a = (i / 10) * Math.PI * 2;
            const r1 = 2.2;
            const r2 = i % 2 ? 7.2 : 8.6;
            return <line key={i} x1={at(Math.cos(a) * r1)} y1={at(Math.sin(a) * r1)} x2={at(Math.cos(a) * r2)} y2={at(Math.sin(a) * r2)} />;
          })}
        </g>
      </svg>
    );
  if (provider === "codex")
    return (
      <svg width={size} height={size} viewBox="0 0 20 20" aria-hidden>
        <rect x="1.5" y="1.5" width="17" height="17" rx="5" fill="#5BB98B" fillOpacity=".16" stroke="#5BB98B" strokeOpacity=".5" />
        <path d="M6 7.5l2.5 2.5L6 12.5M10.5 12.5H14" stroke="#5BB98B" strokeWidth="1.6" fill="none" strokeLinecap="round" strokeLinejoin="round" />
      </svg>
    );
  return (
    <svg width={size} height={size} viewBox="0 0 20 20" aria-hidden>
      <path d="M10 2.5L17.5 16h-15z" fill="#9B8CF0" fillOpacity=".18" stroke="#9B8CF0" strokeWidth="1.5" strokeLinejoin="round" />
      <circle cx="10" cy="11.5" r="1.8" fill="#9B8CF0" />
    </svg>
  );
};
