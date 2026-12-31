import { readFileSync } from "node:fs";
import path from "node:path";

/** The oldest macOS the app runs on, from the app's own Info.plist, so the site cannot disagree with it. "14.0" reads "14". */
const plist = readFileSync(path.join(process.cwd(), "../Resources/Info.plist"), "utf8");
const found = /<key>LSMinimumSystemVersion<\/key>\s*<string>([\d.]+)<\/string>/.exec(plist);
if (!found) throw new Error("LSMinimumSystemVersion is missing in Resources/Info.plist");
export const macos = found[1].replace(/\.0$/, "");
