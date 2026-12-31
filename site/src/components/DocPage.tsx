import type { Metadata } from "next";
import Link from "next/link";
import { site } from "@/config";
import { doc, text } from "@/lib/pages";
import { docSchema } from "@/lib/schema";
import { Footer } from "./Footer";
import { JsonLd } from "./JsonLd";
import { Mark } from "./Mark";
import { Prose } from "./Prose";

export function docMetadata(slug: string): Metadata {
  const { title, description } = doc(slug);
  return {
    title,
    description,
    alternates: { canonical: `/${slug}` },
    openGraph: { type: "article", url: `${site.url}/${slug}`, siteName: "Margin by StampUI", title, description, images: [{ url: "/og.jpg", width: 1200, height: 630, alt: "Margin, a glass side panel for your Mac" }] },
    twitter: { card: "summary_large_image", title, description, images: ["/og.jpg"] },
  };
}

/** A page to read: one column, the same head and foot as the wallpapers page. `children` take the place of all of it, heading too. */
export function DocPage({ slug, children }: { slug: string; children?: React.ReactNode }) {
  const d = doc(slug);
  return (
    <div className="min-h-svh overflow-x-clip bg-ink">
      <a href="#main" className="skip">
        Skip to content
      </a>
      <JsonLd data={docSchema(d)} />
      <header className="mx-auto flex max-w-[1240px] items-center justify-between px-5 pt-6 sm:px-10">
        <Link href="/" className="flex items-center gap-2.5 text-[15px] font-semibold">
          <Mark size={18} /> Margin
        </Link>
        <a href={site.repo} target="_blank" rel="noopener noreferrer" className="text-[14px] text-white/65 hover:text-white">
          GitHub
        </a>
      </header>
      <main id="main" tabIndex={-1} className={`mx-auto px-5 pb-16 outline-none sm:px-10 ${children ? "max-w-[1240px] pt-[6vh]" : "max-w-[760px] pt-[9vh]"}`}>
        {children ?? (
          <>
            <h1 className="text-[34px] leading-[1.1] font-semibold tracking-[-0.03em] text-balance sm:text-[44px]">{d.heading}</h1>
            <p className="mt-4 text-[17px] leading-[1.6] text-pretty text-white/65">{d.lead}</p>
            <Prose md={text(slug)} />
          </>
        )}
      </main>
      <Footer />
    </div>
  );
}
