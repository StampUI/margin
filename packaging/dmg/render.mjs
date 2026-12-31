// Draws background.html to background.tiff (1x and 2x in one file). Only needed after a change to the picture.
// Needs Playwright: PW_DIR=/folder/with/playwright node packaging/dmg/render.mjs
import { createRequire } from "node:module";
import { execFileSync } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url));
const { chromium } = createRequire((process.env.PW_DIR ?? here) + "/")("playwright");
const out = mkdtempSync(join(tmpdir(), "margin-dmg-"));
const browser = await chromium.launch();
const files = [];
for (const scale of [1, 2]) {
  const page = await browser.newPage({ viewport: { width: 680, height: 440 }, deviceScaleFactor: scale });
  await page.goto("file://" + join(here, "background.html"));
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(400);
  files.push(join(out, `${scale}x.png`));
  await page.screenshot({ path: files.at(-1) });
}
await browser.close();
execFileSync("tiffutil", ["-cathidpicheck", ...files, "-out", join(here, "background.tiff")], { stdio: "ignore" });
if (process.env.KEEP) execFileSync("cp", [files[1], process.env.KEEP]);
rmSync(out, { recursive: true });
