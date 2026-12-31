import type { MetadataRoute } from "next";
import { site } from "@/config";
import { DOCS, UPDATED } from "@/lib/pages";

export const dynamic = "force-static";

export default function sitemap(): MetadataRoute.Sitemap {
  return [
    { url: `${site.url}/`, lastModified: UPDATED["/"] },
    ...DOCS.map((d) => ({ url: `${site.url}/${d.slug}`, lastModified: d.updated })),
    { url: `${site.url}/wallpapers`, lastModified: UPDATED["/wallpapers"] },
  ];
}
