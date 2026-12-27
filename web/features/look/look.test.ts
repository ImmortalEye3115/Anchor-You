import { describe, expect, it } from "vitest";
import { fontCss } from "./fonts";
import { BLUE, ORIGINAL, parseColor, tabIcon, themeCss } from "./theme-css";
import { resolveLook } from "./use-look";

const defaults = {
  themeColor: null,
  themeRevision: 0,
  font: null,
  fontRevision: 0,
};
const noPicks = { color: null, font: null };

describe("theme colors", () => {
  it("reads hex and RGB", () => {
    for (const text of [
      "#374A8B",
      "374a8b",
      " rgb(55, 74, 139) ",
      "55,74,139",
      "55 74 139",
    ])
      expect(parseColor(text)).toBe(BLUE);
    expect(parseColor("#38b")).toBe("#3388BB");
    for (const text of ["", "#12345", "300, 0, 0", "blue", "red;}"])
      expect(parseColor(text)).toBeNull();
  });

  it("leaves Anchor's own colors alone", () => {
    expect(themeCss(ORIGINAL)).toBe("");
    expect(tabIcon(ORIGINAL)).toBe("/icons/original.svg");
  });

  it("draws light and dark colors that can be read", () => {
    const luminance = (hex: string) => {
      const [r, g, b] = [1, 3, 5].map((i) => {
        const part = Number.parseInt(hex.slice(i, i + 2), 16) / 255;
        return part <= 0.03928 ? part / 12.92 : ((part + 0.055) / 1.055) ** 2.4;
      });
      return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    };
    const contrast = (a: string, b: string) => {
      const [low, high] = [luminance(a), luminance(b)].sort((x, y) => x - y);
      return (high + 0.05) / (low + 0.05);
    };
    for (const seed of [BLUE, "#B3261E", "#FFE100", "#808080", "#000000"]) {
      const css = themeCss(seed);
      for (const block of css.split("}").slice(0, 2)) {
        const color = (name: string) =>
          new RegExp(`--${name}:(#[0-9a-f]{6})`, "i").exec(block)?.[1] ?? "";
        expect(
          contrast(color("foreground"), color("background")),
        ).toBeGreaterThan(7);
        expect(
          contrast(color("muted-foreground"), color("card")),
        ).toBeGreaterThan(4.5);
        expect(contrast(color("accent-strong"), color("card"))).toBeGreaterThan(
          4.5,
        );
        expect(
          contrast(color("inverse"), color("inverse-foreground")),
        ).toBeGreaterThan(4.5);
      }
    }
  });
});

describe("the look of this browser", () => {
  it("is blue with the usual font at first", () => {
    expect(resolveLook(defaults, noPicks)).toMatchObject({
      color: BLUE,
      font: "sans",
    });
    expect(fontCss("sans")).toBe("");
  });

  it("follows its own pick until there is a new default", () => {
    const picks = {
      color: { value: "#386A20", revision: 0 },
      font: { value: "mono", revision: 0 },
    };
    expect(resolveLook(defaults, picks)).toMatchObject({
      color: "#386A20",
      font: "mono",
    });
    const changed = { ...defaults, themeColor: ORIGINAL, themeRevision: 5 };
    expect(resolveLook(changed, picks)).toMatchObject({
      color: ORIGINAL,
      font: "mono",
    });
    // Undoing it brings the revision back, and the pick with it.
    expect(resolveLook(defaults, picks).color).toBe("#386A20");
  });
});
