# margin.stampui.com

Marketing site for Margin. Next.js (App Router, static export), Tailwind v4, motion. Node 20+ and pnpm.

- Run: `pnpm install && pnpm dev`, then open http://localhost:3000
- Build: `pnpm build` writes the static site to `out/`. Check types with `pnpm typecheck`.
- Preview the build: `pnpm serve` (serves `out/` on port 4321)
- Deploy: Cloudflare Workers static assets, `pnpm build` and then `wrangler deploy` (see `wrangler.jsonc`). `src/worker.js` runs only for `/film/`: it answers range requests, which Safari needs to play a video.
- The film is in `public/film/`: two sizes, a poster and captions.
- Features, shortcuts and quick add phrases: all in `src/lib/features.ts`. The home page, `/features` and `/llms-full.txt` read from it.
- Reading pages (`/help`, `/ai-quota`, `/end-of-day`, `/compare`): the text is in `content/*.md`, titles and dates in `src/lib/pages.ts`. The same text makes `/llms-full.txt`, the FAQ data and the sitemap, so change it in one place. Set `updated` when the text changes. Facts about other apps carry the date in `CHECKED`: check them again before you change it.
- The build reads the oldest macOS version from `../Resources/Info.plist`, so build it inside the full repository.
- Links and the main button live in `src/config.ts`. Switch `primary` to a download when a public build exists.
- The panel on the page is a real React component in `src/components/panel/`. Demo data is in `src/lib/demo.ts`.
- `public/og.png` is drawn by the app itself: `MARGIN_DEMO=1 MARGIN_SIZE=1200x630 MARGIN_SNAPSHOT=og.png swift run`, scaled to 1200x630.
