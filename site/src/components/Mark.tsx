/** The Margin mark: a day with a margin cut from its right side. `lit` paints the slice orange. */
export function Mark({ size = 15, lit = false }: { size?: number; lit?: boolean }) {
  return (
    <svg width={size} height={size} viewBox="0 0 64 64" aria-hidden className="shrink-0">
      <path d="M37.5 4.7A28 28 0 1 0 37.5 59.3Z" fill="currentColor" />
      <path d="M45 7.1A28 28 0 0 1 45 56.9Z" fill={lit ? "#FF7E50" : "currentColor"} />
    </svg>
  );
}
