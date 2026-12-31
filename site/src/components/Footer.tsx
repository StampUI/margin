import Link from "next/link";
import { site } from "@/config";

const PAGES = [
  ["/features", "Features"],
  ["/help", "Help"],
  ["/ai-quota", "AI quota"],
  ["/end-of-day", "End of day"],
  ["/compare", "Compare"],
  ["/wallpapers", "Wallpapers"],
] as const;

export function Footer() {
  return (
    <footer className="relative z-10 px-5 py-8 sm:px-10">
      <div className="mx-auto flex max-w-[1180px] flex-col gap-5 text-[13.5px] text-white/65 sm:flex-row sm:items-center sm:justify-between">
        <p className="shrink-0">
          <span className="font-semibold text-white">Margin</span>
          <span className="mx-2 text-white/30">/</span>
          <a href={site.stampui} className="hover:text-white">
            A StampUI project
          </a>
        </p>
        <nav aria-label="Footer" className="flex flex-wrap gap-x-6 gap-y-2.5 sm:justify-end">
          {PAGES.map(([href, label]) => (
            <Link key={href} href={href} className="hover:text-white">
              {label}
            </Link>
          ))}
          <a href={site.repo} target="_blank" rel="noopener noreferrer" className="hover:text-white">
            GitHub
          </a>
          <a href={site.license} target="_blank" rel="noopener noreferrer" className="hover:text-white">
            MIT License
          </a>
        </nav>
      </div>
    </footer>
  );
}
