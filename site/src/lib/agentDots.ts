/**
 * The agent status mark: a 3 by 3 grid of dots. Pure maths, shared with the app.
 * Dots are numbered in reading order:
 *   0 1 2
 *   3 4 5
 *   6 7 8
 */
export type DotMode = "think" | "scan" | "run" | "edit" | "ripple";

export const DOT_PERIOD: Record<DotMode, number> = { think: 1.1, scan: 1.3, run: 0.9, edit: 1.4, ripple: 1.2 };

export function dotMode(status: string): DotMode {
  const s = status.trim().toLowerCase();
  if (s.startsWith("thinking")) return "think";
  if (/^(reading|searching|browsing)/.test(s)) return "scan";
  if (s.startsWith("running")) return "run";
  if (/^(editing|writing)/.test(s)) return "edit";
  return "ripple";
}

const RING = [0, 1, 2, 5, 8, 7, 6, 3]; // clockwise round the outside
const clamp = (v: number) => (v < 0 ? 0 : v > 1 ? 1 : v);

/** Brightness 0..1 for each of the 9 dots at time `t` seconds. */
export function dotPattern(mode: DotMode, t: number): number[] {
  const phase = (((t / DOT_PERIOD[mode]) % 1) + 1) % 1;
  const out = new Array<number>(9).fill(0);
  switch (mode) {
    case "think": {
      // A comet runs clockwise; its tail fades over four dots. The centre breathes.
      const head = phase * 8;
      RING.forEach((dot, k) => {
        const behind = (head - k + 8) % 8;
        out[dot] = behind < 4 ? Math.pow(1 - behind / 4, 1.6) : 0;
      });
      out[4] = 0.22 + 0.28 * (0.5 + 0.5 * Math.sin(2 * Math.PI * (t / (DOT_PERIOD.think * 2))));
      break;
    }
    case "scan": {
      // A column of light, left to right and back.
      const x = 1 - Math.cos(2 * Math.PI * phase); // 0..2..0
      for (let i = 0; i < 9; i++) out[i] = clamp(1 - Math.abs((i % 3) - x) * 0.85);
      break;
    }
    case "run": {
      // A diagonal wave from bottom left to top right.
      const w = phase * 6.4 - 1.2;
      for (let i = 0; i < 9; i++) {
        const d = (2 - Math.floor(i / 3)) + (i % 3); // 0 at bottom left, 4 at top right
        out[i] = clamp(1 - Math.abs(d - w) / 1.3);
      }
      break;
    }
    case "edit": {
      // Dots fill one by one in reading order, hold, then clear.
      const filled = phase < 0.64 ? (phase / 0.64) * 9 : 9;
      const fade = phase < 0.78 ? 1 : 1 - (phase - 0.78) / 0.22;
      for (let i = 0; i < 9; i++) out[i] = clamp(filled - i) * clamp(fade);
      break;
    }
    case "ripple": {
      // A ring of light from the centre outward.
      const r = phase * 2.1;
      for (let i = 0; i < 9; i++) {
        const dx = (i % 3) - 1;
        const dy = Math.floor(i / 3) - 1;
        out[i] = clamp(1 - Math.abs(Math.hypot(dx, dy) - r) / 0.6);
      }
      break;
    }
  }
  return out;
}

/** What reduced motion shows: a still, readable mark. */
export const DOT_STILL = [0.35, 0.6, 0.35, 0.6, 1, 0.6, 0.35, 0.6, 0.35];
