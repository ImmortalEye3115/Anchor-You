import { describe, expect, it } from "vitest";
import { isMarkdownPaste } from "./markdown-paste";

describe("isMarkdownPaste", () => {
  it.each([
    "# Title\n\nText",
    "Text\n## Part\nMore",
    "- one\n- two",
    "1. one\n2. two",
    "- [ ] a\n- [x] b",
    "Run:\n```\nls\n```",
    "See [docs](https://example.com).",
  ])("takes %j", (text) => expect(isMarkdownPaste(text)).toBe(true));

  it.each([
    "",
    "Just a sentence.",
    "#!/bin/sh\n\n## Setup\nls",
    "# a comment\nls -la\n# another\npwd",
    'services:\n  app:\n    ports:\n      - "80:80"\n      - "81:81"',
    "- one item",
  ])("leaves %j", (text) => expect(isMarkdownPaste(text)).toBe(false));

  it("leaves text that already has formatting", () => {
    expect(isMarkdownPaste("## Part", "<h2>Part</h2>")).toBe(false);
  });
  it("takes markdown copied from a code editor", () => {
    expect(isMarkdownPaste("## Part", "<div><span>## Part</span></div>")).toBe(
      true,
    );
  });
});
