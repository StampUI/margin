import type { Metadata } from "next";
import Link from "next/link";
import { Footer } from "@/components/Footer";
import { Mark } from "@/components/Mark";
import { site } from "@/config";
import { file, pinUrl, preview, WALLPAPERS } from "@/lib/wallpapers";

const title = "Free 4K wallpapers for Mac and phone";
const description = "Six calm wallpapers by Margin, in 4K for your desktop and full size for your phone. Free to download.";

export const metadata: Metadata = {
  title: `${title} | Margin`,
  description,
  alternates: { canonical: "/wallpapers" },
  openGraph: { type: "website", url: `${site.url}/wallpapers`, siteName: "Margin by StampUI", title, description, images: [{ url: "/walls/og.jpg", width: 1200, height: 630, alt: "Six Margin wallpapers" }] },
  twitter: { card: "summary_large_image", title, description, images: ["/walls/og.jpg"] },
};

const PILL = "flex h-9 items-center rounded-full px-4 text-[13.5px] font-medium transition-colors";

export default function Wallpapers() {
  return (
    <div className="min-h-svh bg-ink">
      <header className="mx-auto flex max-w-[1240px] items-center justify-between px-5 pt-6 sm:px-10">
        <Link href="/" className="flex items-center gap-2.5 text-[15px] font-semibold">
          <Mark size={18} /> Margin
        </Link>
        <a href={site.repo} target="_blank" rel="noopener noreferrer" className="text-[14px] text-white/65 hover:text-white">
          GitHub
        </a>
      </header>
      <main className="mx-auto max-w-[1240px] px-5 pt-[9vh] pb-16 sm:px-10">
        <h1 className="text-[44px] leading-[1.03] font-semibold tracking-[-0.035em] sm:text-[72px]">Wallpapers</h1>
        <p className="mt-3 text-[17px] text-white/65">Six, in 4K. Free.</p>
        <ul className="mt-10 grid gap-x-5 gap-y-10 md:grid-cols-2">
          {WALLPAPERS.map((w, i) => (
            <li key={w.id} id={w.id} className="scroll-mt-8">
              <a href={file(w.id, "4k")} download className="wall group" aria-label={`Download ${w.name} for desktop, 4K`}>
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={preview(w.id)} alt={`${w.name} wallpaper, ${w.note.toLowerCase()}`} width={1280} height={720} loading={i < 2 ? "eager" : "lazy"} />
                <span className="wall-phone" aria-hidden>
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={preview(w.id, "phone")} alt="" width={480} height={1043} loading="lazy" />
                </span>
              </a>
              <div className="mt-3.5 flex flex-wrap items-center gap-2">
                <h2 className="mr-auto text-[17px] font-semibold">{w.name}</h2>
                <a href={file(w.id, "4k")} download className={`${PILL} bg-white text-[#0a0f16] hover:bg-white/85`}>Mac 4K</a>
                <a href={file(w.id, "phone")} download className={`${PILL} bg-white/10 hover:bg-white/18`}>Phone</a>
                <a href={pinUrl(w)} target="_blank" rel="noopener noreferrer" className={`${PILL} bg-white/10 hover:bg-white/18`} aria-label={`Save ${w.name} to Pinterest`}>Pin</a>
              </div>
            </li>
          ))}
        </ul>
      </main>
      <Footer />
    </div>
  );
}
