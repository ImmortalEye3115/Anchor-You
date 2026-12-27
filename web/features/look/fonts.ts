import { api } from "@/lib/api/client";
import type { UploadedFont } from "./api";

export const BUILT_IN_FONTS = [
  { id: "sans", name: "Sans" },
  { id: "serif", name: "Serif" },
  { id: "mono", name: "Mono" },
  { id: "system", name: "System" },
] as const;

export const USUAL_FONT = "sans";

const FALLBACK =
  'var(--font-dm-sans),ui-sans-serif,system-ui,"Segoe UI",sans-serif';

const FAMILIES: Record<string, string> = {
  sans: FALLBACK,
  serif: "var(--font-literata),Georgia,serif",
  mono: "var(--font-mono)",
  system: 'system-ui,-apple-system,"Segoe UI",Roboto,sans-serif',
};

/** The CSS font-family of a built-in or uploaded font. */
export const fontFamily = (id: string): string =>
  FAMILIES[id] ?? `"anchor-${id}",${FALLBACK}`;

/** Only the app's sans changes: code keeps its mono, the name its serif. */
export const fontCss = (id: string): string =>
  id === USUAL_FONT ? "" : `:root:root{--font-sans:${fontFamily(id)}}`;

const loading = new Map<string, Promise<void>>();

/** Makes an uploaded font ready to draw with, once for each page. */
export function loadFont(font: UploadedFont): Promise<void> {
  const started = loading.get(font.id);
  if (started) return started;
  const work = Promise.all(
    font.files.map(async (file) => {
      const data = await api
        .get(`api/fonts/${font.id}/files/${file.id}`)
        .arrayBuffer();
      const face = new FontFace(`anchor-${font.id}`, data, {
        weight: file.isVariable ? "100 900" : String(file.weight),
        style: file.isItalic ? "italic" : "normal",
      });
      document.fonts.add(await face.load());
    }),
  ).then(() => {});
  loading.set(font.id, work);
  // Another visit to the settings tries again.
  work.catch(() => loading.delete(font.id));
  return work;
}
