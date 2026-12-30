const LINES = [
  "What is due today always finds you.",
  "The big things are quieter.",
  "They wait, untouched, until they are late.",
  "Margin keeps your whole day in one place, and brings the quiet things back.",
];

export function Statements() {
  return (
    <section aria-label="Why Margin" className="relative bg-ink px-6 pt-28 pb-36 sm:pt-40 sm:pb-52">
      <div className="mx-auto max-w-[860px] space-y-10 sm:space-y-14">
        {LINES.map((l, i) => (
          <p key={i} className="reveal text-[28px] leading-[1.18] font-medium tracking-[-0.025em] text-balance sm:text-[44px]">
            <span className="sharp block text-white">{l}</span>
            <span aria-hidden className="soft block text-white">
              {l}
            </span>
          </p>
        ))}
      </div>
    </section>
  );
}
