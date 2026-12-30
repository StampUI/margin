import { site } from "@/config";

export function Footer() {
  return (
    <footer className="border-t border-white/[.07] bg-ink px-5 py-10 sm:px-10">
      <div className="mx-auto flex max-w-[1180px] flex-col gap-5 text-[13.5px] text-white/65 sm:flex-row sm:items-center sm:justify-between">
        <p>
          <span className="font-semibold text-white">Margin</span>
          <span className="mx-2 text-white/30">/</span>
          <a href={site.stampui} className="hover:text-white">
            A StampUI project
          </a>
        </p>
        <nav aria-label="Footer" className="flex gap-6">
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
