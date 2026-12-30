import { site } from "@/config";

/** Drawn for Margin by a small program. Files live in public/walls. */
export const WALLPAPERS = [
  { id: "drift", name: "Drift", note: "Blue mist" },
  { id: "dusk", name: "Dusk", note: "Pink over violet" },
  { id: "fold", name: "Fold", note: "Blue and ember ribbons" },
  { id: "reed", name: "Reed", note: "Sky behind ribbed glass" },
  { id: "fern", name: "Fern", note: "Deep green water" },
  { id: "dawn", name: "Dawn", note: "First light on a black planet" },
] as const;

export type Wallpaper = (typeof WALLPAPERS)[number];
export const preview = (id: string, kind: "desktop" | "phone" = "desktop") => `/walls/${id}-${kind}.webp`;
export const file = (id: string, kind: "4k" | "phone") => `/walls/margin-${id}-${kind}.jpg`;
export const pinUrl = (w: Wallpaper) =>
  `https://www.pinterest.com/pin/create/button/?${new URLSearchParams({
    url: `${site.url}/wallpapers#${w.id}`,
    media: `${site.url}/walls/pin-${w.id}.jpg`,
    description: `${w.name}: ${w.note.toLowerCase()}. Free 4K wallpaper for Mac and phone, by Margin.`,
  })}`;
