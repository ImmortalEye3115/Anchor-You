import {
  argbFromHex,
  Hct,
  hexFromArgb,
  MaterialDynamicColors,
  SchemeMonochrome,
  SchemeTonalSpot,
  TonalPalette,
} from "@material/material-color-utilities";

/** Stored instead of a color: the look Anchor has without a theme. */
export const ORIGINAL = "anchor";

export const BLUE = "#374A8B";

export const SWATCHES = [
  { value: ORIGINAL, name: "Original Anchor" },
  { value: BLUE, name: "Blue" },
  { value: "#6750A4", name: "Purple" },
  { value: "#A13F6C", name: "Pink" },
  { value: "#B3261E", name: "Red" },
  { value: "#8A5A00", name: "Amber" },
  { value: "#386A20", name: "Green" },
  { value: "#006A6A", name: "Teal" },
] as const;

export const colorName = (value: string): string =>
  SWATCHES.find((swatch) => swatch.value === value)?.name ?? value;

/** Reads “#374A8B”, “374a8b”, “#38b”, “rgb(55, 74, 139)” or “55 74 139”. */
export function parseColor(text: string): string | null {
  const typed = text.trim().toUpperCase();
  const hex = /^#?([0-9A-F]{6}|[0-9A-F]{3})$/.exec(typed)?.[1];
  if (hex)
    return `#${hex.length === 3 ? hex.replace(/./g, (digit) => digit + digit) : hex}`;
  const parts =
    /^(?:RGB)?\s*\(?\s*(\d{1,3})[\s,]+(\d{1,3})[\s,]+(\d{1,3})\s*\)?$/
      .exec(typed)
      ?.slice(1)
      .map(Number);
  if (!parts || parts.some((part) => part > 255)) return null;
  return `#${parts.map((part) => part.toString(16).padStart(2, "0")).join("")}`.toUpperCase();
}

type Vars = Record<string, string>;

const tone = (palette: TonalPalette, at: number) =>
  hexFromArgb(palette.tone(at));

const palettes = (seed: string) => {
  const { hue, chroma } = Hct.fromInt(argbFromHex(seed));
  const isGray = chroma < 5;
  return {
    main: TonalPalette.fromHueAndChroma(hue, isGray ? 0 : 36),
    soft: TonalPalette.fromHueAndChroma(hue, isGray ? 0 : 16),
  };
};

/** The app icon: the same tones as the one on a phone's home screen. */
function logoColors(seed: string, isDark: boolean): Vars {
  if (seed === BLUE && !isDark)
    return {
      "logo-page": "#BCCBFF",
      "logo-head": "#374A8B",
      "logo-line": "#DEE1F8",
      "logo-anchor": "#2D3141",
    };
  const { main, soft } = palettes(seed);
  return isDark
    ? {
        "logo-page": tone(main, 20),
        "logo-head": tone(main, 80),
        "logo-line": tone(soft, 70),
        "logo-anchor": tone(main, 90),
      }
    : {
        "logo-page": tone(main, 80),
        "logo-head": tone(main, 30),
        "logo-line": tone(soft, 90),
        "logo-anchor": tone(soft, 20),
      };
}

/**
 * The mobile app's `wallpaperColors`, in the web app's names. Note, tag,
 * highlight and status colors keep their meaning, so they stay as they are.
 */
function themeColors(seed: string, isDark: boolean) {
  const source = Hct.fromInt(argbFromHex(seed));
  const isGray = source.chroma < 5;
  const Scheme = isGray ? SchemeMonochrome : SchemeTonalSpot;
  const scheme = new Scheme(source, isDark, 0);
  const m3 = new MaterialDynamicColors();
  const hex = (color: { getArgb: (s: typeof scheme) => number }) =>
    hexFromArgb(color.getArgb(scheme));

  const primary = hex(m3.primary());
  const onPrimary = hex(m3.onPrimary());
  const page = hex(isDark ? m3.surface() : m3.surfaceContainer());
  const card = hex(isDark ? m3.surfaceContainer() : m3.surface());
  const border = hex(m3.outlineVariant());
  const muted = hex(m3.onSurfaceVariant());
  const text = hex(m3.onSurface());
  const app: Vars = {
    background: page,
    foreground: text,
    card,
    popover: card,
    primary,
    muted: hex(m3.surfaceContainerHigh()),
    "muted-foreground": muted,
    accent: primary,
    "accent-strong": primary,
    "accent-ink": primary,
    border,
    divider: `color-mix(in srgb, ${card}, ${border})`,
    input: hex(m3.outline()),
    ring: primary,
    sidebar: hex(
      isDark ? m3.surfaceContainerLowest() : m3.surfaceContainerHigh(),
    ),
    "sidebar-accent": card,
    inverse: primary,
    "inverse-foreground": onPrimary,
    // The gray scheme's container is too close to its primary to read.
    "inverse-link": hex(isGray ? m3.inversePrimary() : m3.primaryContainer()),
    "inverse-danger": hex(m3.errorContainer()),
    "check-mark": onPrimary,
    "decor-glow": primary,
    ...logoColors(seed, isDark),
  };
  const plainNote: Vars = {
    note: isDark ? page : card,
    "note-surface": isDark ? card : page,
    "note-border": border,
    "note-pattern": isDark ? page : card,
    "note-muted": muted,
  };
  return { app, plainNote };
}

const rule = (selector: string, vars: Vars) =>
  `${selector}{${Object.entries(vars)
    .map(([name, value]) => `--${name}:${value}`)
    .join(";")}}`;

/** Doubled selectors win over the built-in colors, wherever this is placed. */
export function themeCss(color: string): string {
  if (color === ORIGINAL) return "";
  const light = themeColors(color, false);
  const dark = themeColors(color, true);
  return [
    rule(":root:root,.light.light", light.app),
    rule(".dark.dark", dark.app),
    rule(':root [data-note=""][data-note=""]', light.plainNote),
    rule('.dark.dark [data-note=""][data-note=""]', dark.plainNote),
  ].join("");
}

const PAPER =
  '<path d="M0 276h1024v748H0z" fill="var(--logo-page)"/><path d="M0 0h1024v276H0z" fill="var(--logo-head)"/>';
const LINES =
  '<g fill="var(--logo-line)"><rect x="171" y="388" width="682" height="65" rx="32.5"/><rect x="171" y="537" width="295" height="65" rx="32.5"/><rect x="171" y="685" width="226" height="65" rx="32.5"/></g>';
// Material's anchor symbol (Apache 2.0), with a rounded crossbar.
const ANCHOR =
  '<g fill="var(--logo-anchor)"><path transform="translate(466.167 487.444) scale(18.2778)" d="M8.88,21.45q-1.6-0.55-2.9-1.5T3.84,17.73T3,15V12l4,3L5.45,16.55q0.73,1.27 2.3,2.2Q9.33,19.68 11,19.93V11H8V9h3V7.82Q10.13,7.5 9.56,6.74Q9,5.97 9,5Q9,3.75 9.88,2.88T12,2t2.13,0.88T15,5q0,0.97-0.56,1.74T13,7.82V9h3v2H13v8.93q1.68-0.25 3.25-1.18t2.3-2.2L17,15l4-3v3q0,1.45-0.84,2.73t-2.14,2.22t-2.9,1.5Q13.53,22 12,22T8.88,21.45ZM12,6q0.43,0 0.71-0.29Q13,5.43 13,5T12.71,4.29T12,4T11.29,4.29T11,5t0.29,0.71T12,6Z"/><rect x="595" y="652" width="182" height="37" rx="18.5"/></g>';

/** What is drawn on the icon's page, in its 1024 by 1024 units. */
export const LOGO_DRAWING = PAPER + LINES + ANCHOR;
export const LOGO_RADIUS = 230;

/** The browser tab's icon, which follows the system's light and dark. */
export function tabIcon(color: string): string {
  if (color === ORIGINAL) return "/icons/original.svg";
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><style>${rule(":root", logoColors(color, false))}@media (prefers-color-scheme:dark){${rule(":root", logoColors(color, true))}}</style><clipPath id="c"><rect width="1024" height="1024" rx="${LOGO_RADIUS}"/></clipPath><g clip-path="url(#c)">${LOGO_DRAWING}</g></svg>`;
  return `data:image/svg+xml,${encodeURIComponent(svg)}`;
}
