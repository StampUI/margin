import { site } from "@/config";
import { GROUPS } from "./features";
import { text, type Doc } from "./pages";
import { macos } from "./project";

const APP = `${site.url}/#app`;
const MAKER = { "@type": "Organization", "@id": `${site.stampui}/#organization`, name: "StampUI", url: site.stampui };

/** Only facts. No rating and no review count: there are none. */
export const appSchema = {
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "SoftwareApplication",
      "@id": APP,
      name: site.name,
      alternateName: "Margin for Mac",
      description: site.description,
      url: site.url,
      image: `${site.url}/og.jpg`,
      applicationCategory: "UtilitiesApplication",
      operatingSystem: `macOS ${macos} or later`,
      isAccessibleForFree: true,
      offers: { "@type": "Offer", price: "0", priceCurrency: "USD" },
      license: site.license,
      downloadUrl: site.download,
      sameAs: site.repo,
      softwareHelp: { "@type": "WebPage", url: `${site.url}/help` },
      featureList: [
        "Opens from the menu bar clock",
        "Tasks with steps and due dates",
        "Apple Calendar events and due Apple Reminders",
        "Claude Code, Codex and Antigravity quota",
        "End of day summary",
        "Blurs during calls",
        "Parks half-written text and puts it back",
      ],
      publisher: MAKER,
    },
    {
      "@type": "VideoObject",
      name: "Margin in 22 seconds",
      description: "Click the menu bar clock on a Mac: tasks, today's meetings, AI accounts, parked prompts and a blur for screen sharing.",
      thumbnailUrl: `${site.url}/film/poster.jpg`,
      contentUrl: `${site.url}/film/margin.mp4`,
      uploadDate: "2027-01-01",
      duration: "PT22S",
      inLanguage: "en",
      publisher: MAKER,
      about: { "@id": APP },
    },
    { "@type": "WebSite", "@id": `${site.url}/#site`, name: "Margin for Mac", url: site.url, inLanguage: "en", publisher: MAKER, about: { "@id": APP } },
  ],
};

export function docSchema(d: Doc) {
  const url = `${site.url}/${d.slug}`;
  return {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": d.faq ? "FAQPage" : "WebPage",
        "@id": url,
        url,
        name: d.title,
        description: d.description,
        inLanguage: "en",
        dateModified: d.updated,
        isPartOf: { "@id": `${site.url}/#site` },
        about: { "@id": APP },
        ...(d.faq ? { mainEntity: questions(text(d.slug)) } : {}),
        ...(d.slug === "features" ? { mainEntity: features() } : {}),
      },
      {
        "@type": "BreadcrumbList",
        itemListElement: [
          { "@type": "ListItem", position: 1, name: site.name, item: site.url },
          { "@type": "ListItem", position: 2, name: d.heading, item: url },
        ],
      },
    ],
  };
}

/** Every feature in full, because the page itself shows pictures and few words. */
const features = () => ({
  "@type": "ItemList",
  itemListElement: GROUPS.flatMap((g) => g.features).map((f, i) => ({ "@type": "ListItem", position: i + 1, name: f.name, description: plain(f.text) })),
});

/** Each "### question" and the text under it, as shown on the page. */
function questions(md: string) {
  return md
    .split(/^#{2,3} /m)
    .filter((part) => part.split("\n")[0].endsWith("?"))
    .map((part) => {
      const [name, ...rest] = part.split("\n");
      return { "@type": "Question", name, acceptedAnswer: { "@type": "Answer", text: plain(rest.join("\n")) } };
    });
}

const plain = (md: string) =>
  md
    .replace(/^```.*$/gm, "")
    .replace(/^\|[ :|-]+\|$/gm, "")
    .replace(/^\| (.*) \|$/gm, (_, row: string) => row.split(" | ").join(", "))
    .replace(/\[([^\]]+)\]\([^)]+\)/g, "$1")
    .replace(/\*\*|`/g, "")
    .replace(/\n{2,}/g, "\n")
    .trim();

