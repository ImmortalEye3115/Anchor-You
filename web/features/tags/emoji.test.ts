import { describe, expect, it } from "vitest";
import groups from "@/lib/design/emoji.json";
import { type EmojiGroup, readEmoji, searchEmoji } from "./emoji";

const all = groups as unknown as EmojiGroup[];

describe("readEmoji", () => {
  it.each(["🛒", "👩🏽‍🚀", "🇦🇺", "❤️", "1️⃣"])("takes %s", (emoji) => {
    expect(readEmoji(` ${emoji} `)).toBe(emoji);
  });
  it.each(["", "cart", "1", "🛒🛒", "🛒 x"])("refuses %j", (text) => {
    expect(readEmoji(text)).toBeNull();
  });
  it("takes every emoji of the list", () => {
    const refused = all
      .flatMap(([, items]) => items)
      .filter(([emoji]) => readEmoji(emoji) !== emoji);
    expect(refused).toEqual([]);
  });
});

describe("searchEmoji", () => {
  it("puts names before other words", () => {
    const found = searchEmoji(all, "car").map(([emoji]) => emoji);
    expect(found.indexOf("🥕")).toBeGreaterThan(-1);
    expect(searchEmoji(all, "shopping cart")[0][0]).toBe("🛒");
  });
  it("wants every word", () => {
    expect(searchEmoji(all, "red heart")[0][0]).toBe("❤️");
    expect(searchEmoji(all, "red zebra")).toEqual([]);
  });
});
