import { fontCss } from "./fonts";
import { BLUE, tabIcon, themeCss } from "./theme-css";

const STYLE_ID = "look";
const SAVED = "anchor.look";

/** What the page starts with: the last look here, else the usual one. */
interface SavedLook {
  color: string;
  css: string;
  icon: string;
}

export const usualLookCss = themeCss(BLUE);

function show({ color, css, icon }: SavedLook) {
  const style = document.getElementById(STYLE_ID);
  if (style && style.textContent !== css) style.textContent = css;
  document.documentElement.dataset.look = color;
  for (const link of document.querySelectorAll<HTMLLinkElement>(
    'link[rel~="icon"]',
  )) {
    if (link.getAttribute("href") === icon) continue;
    link.type = "image/svg+xml";
    link.removeAttribute("sizes");
    link.href = icon;
  }
}

export function applyLook(color: string, font: string): void {
  const look = {
    color,
    css: themeCss(color) + fontCss(font),
    icon: tabIcon(color),
  };
  show(look);
  try {
    localStorage.setItem(SAVED, JSON.stringify(look));
  } catch {}
}

/** `show` for the last look here, before the first paint: nothing flashes by. */
export const lookScript = `(() => {
  const html = document.documentElement;
  html.dataset.look = "${BLUE}";
  try {
    const saved = JSON.parse(localStorage.getItem("${SAVED}"));
    if (!saved) return;
    document.getElementById("${STYLE_ID}").textContent = saved.css;
    html.dataset.look = saved.color;
    for (const link of document.querySelectorAll('link[rel~="icon"]')) {
      link.type = "image/svg+xml";
      link.removeAttribute("sizes");
      link.href = saved.icon;
    }
  } catch {}
})();`;
