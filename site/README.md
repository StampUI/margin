# margin.stampui.com

Marketing site for Margin. Next.js (App Router, static export), Tailwind v4, motion. Node 20+ and pnpm.

- Run: `pnpm install && pnpm dev`, then open http://localhost:3000
- Build: `pnpm build` writes the static site to `out/`. Check types with `pnpm typecheck`.
- Preview the build: `pnpm serve` (serves `out/` on port 4321)
- Deploy: Cloudflare Pages, build command `pnpm build`, output directory `out`, root directory `site`. Point margin.stampui.com at it.
- Links and the main button live in `src/config.ts`. Switch `primary` to a download when a public build exists.
- The panel on the page is a real React component in `src/components/panel/`. Demo data is in `src/lib/demo.ts`.
- `public/og.png` is drawn by the app itself: `MARGIN_DEMO=1 MARGIN_SIZE=1200x630 MARGIN_SNAPSHOT=og.png swift run`, scaled to 1200x630.
