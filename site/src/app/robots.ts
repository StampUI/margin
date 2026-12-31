import type { MetadataRoute } from "next";
import { site } from "@/config";

export const dynamic = "force-static";

/** Everyone may read everything. The names are here so that nobody has to guess whether AI search is welcome. */
const AI = [
  "OAI-SearchBot", "ChatGPT-User", "GPTBot",
  "Claude-SearchBot", "Claude-User", "ClaudeBot",
  "PerplexityBot", "Perplexity-User",
  "Google-Extended", "Applebot-Extended",
];

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      { userAgent: "*", allow: "/" },
      { userAgent: AI, allow: "/" },
    ],
    sitemap: `${site.url}/sitemap.xml`,
  };
}
