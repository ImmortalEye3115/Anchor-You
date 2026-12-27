import { describe, expect, it } from "vitest";
import { follow, linesAt } from "./markdown-lines";

describe("lines put into Markdown", () => {
  const put = (marked: string) => {
    const index = marked.indexOf("|");
    const text = marked.replace("|", "");
    const { at, insert } = linesAt(text, index, ["X", "Y"]);
    return text.slice(0, at) + insert + text.slice(at);
  };

  it.each([
    ["|", "X\nY"],
    ["|one\ntwo", "X\nY\none\ntwo"],
    ["one\n|two", "one\nX\nY\ntwo"],
    ["o|ne\ntwo", "one\nX\nY\ntwo"],
    ["one\ntwo|", "one\ntwo\nX\nY"],
    ["one\n|", "one\nX\nY"],
  ])("stand alone in %j", (before, after) => {
    expect(put(before)).toBe(after);
  });

  it("go where the text has moved to", () => {
    expect(follow(4, "one\ntwo", "zero\none\ntwo")).toBe(9);
    expect(follow(2, "one\ntwo", "one\ntwo three")).toBe(2);
    expect(follow(6, "one\ntwo", "o")).toBe(1);
  });
});
