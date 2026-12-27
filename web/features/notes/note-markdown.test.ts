import Delta from "quill-delta";
import { describe, expect, it } from "vitest";
import { deltaToMarkdown, markdownToDelta } from "./note-markdown";
import type { QuillOp } from "./quill";

const op = (insert: string, attributes?: Record<string, unknown>): QuillOp =>
  attributes ? { insert, attributes } : { insert };
const joined = (ops: QuillOp[]) => {
  const delta = new Delta();
  for (const one of ops) delta.push(one as never);
  return delta.ops;
};
const PHOTO = "![a photo.jpg](/api/notes/n-1/attachments/a-1#small)";

/** The same notes as in the mobile app's markdown_test.dart. */
const CASES: [string, QuillOp[], string][] = [
  [
    "headings and blank lines",
    [
      op("Title"),
      op("\n", { header: 1 }),
      op("Intro\n\n\nSection"),
      op("\n", { header: 2 }),
      op("Body\n"),
    ],
    "# Title\nIntro\n\n\n## Section\nBody",
  ],
  [
    "inline marks",
    [
      op("plain "),
      op("bold", { bold: true }),
      op(" "),
      op("italic", { italic: true }),
      op(" "),
      op("both", { bold: true, italic: true }),
      op(" "),
      op("struck", { strike: true }),
      op(" "),
      op("under", { underline: true }),
      op(" "),
      op("site", { link: "https://example.com" }),
      op("\n"),
    ],
    "plain **bold** *italic* ***both*** ~~struck~~ <u>under</u> [site](https://example.com)",
  ],
  [
    "highlights",
    [
      op("yellow", { highlight: "yellow" }),
      op(" "),
      op("red", { highlight: "red" }),
      op(" "),
      op("a ", { highlight: "yellow" }),
      op("bold", { highlight: "yellow", bold: true }),
      op("\n"),
    ],
    '==yellow== <mark data-color="red">red</mark> ==a **bold**==',
  ],
  [
    "nested lists",
    [
      op("one"),
      op("\n", { list: "bullet" }),
      op("nested"),
      op("\n", { list: "bullet", indent: 1 }),
      op("deep"),
      op("\n", { list: "bullet", indent: 2 }),
      op("first"),
      op("\n", { list: "ordered" }),
      op("second"),
      op("\n", { list: "ordered" }),
      op("todo"),
      op("\n", { list: "unchecked" }),
      op("done"),
      op("\n", { list: "checked" }),
    ],
    "- one\n    - nested\n        - deep\n1. first\n2. second\n- [ ] todo\n- [x] done",
  ],
  [
    "quote and code block",
    [
      op("Note this"),
      op("\n", { blockquote: true }),
      op("  const x = 1;"),
      op("\n", { "code-block": true }),
      op("# not a heading"),
      op("\n", { "code-block": true }),
      op("after\n"),
    ],
    "> Note this\n```\n  const x = 1;\n# not a heading\n```\nafter",
  ],
  [
    "text that looks like markdown",
    [
      op(
        "2 * 3 = 6\n# not a heading\n- not a bullet\n12. not a number\nsnake_case_name\n  - nor this\n[a](b) and &amp; stay\nx==y ~~ z\n",
      ),
    ],
    "2 \\* 3 = 6\n\\# not a heading\n\\- not a bullet\n12\\. not a number\nsnake_case_name\n  \\- nor this\n\\[a](b) and \\&amp; stay\nx\\=\\=y \\~\\~ z",
  ],
  [
    "what the editor has no format for",
    [
      op(
        "Run `ls -a *.md` now\n\n---\n\n| a | b |\n|---|---|\n![cat](cat.png)\n",
      ),
    ],
    "Run `ls -a *.md` now\n\n---\n\n| a | b |\n|---|---|\n![cat](cat.png)",
  ],
  [
    "a bare link",
    [
      op("see "),
      op("https://example.com/a", { link: "https://example.com/a" }),
      op(" now\n"),
    ],
    "see https://example.com/a now",
  ],
  [
    "files in the text, also indented and right under a list",
    [
      op("item"),
      op("\n", { list: "bullet" }),
      op(PHOTO),
      op("\n", { indent: 1 }),
      op(`${PHOTO}\nend\n`),
    ],
    `- item\n    ${PHOTO}\n${PHOTO}\nend`,
  ],
];

describe("Markdown mode", () => {
  for (const [name, ops, markdown] of CASES) {
    it(`${name}: to Markdown`, () =>
      expect(deltaToMarkdown(ops)).toBe(markdown));
    it(`${name}: from Markdown`, () =>
      expect(markdownToDelta(markdown).ops).toEqual(joined(ops)));
  }

  it("reads Markdown written by hand", () => {
    expect(
      markdownToDelta(
        "***bold italic***, **bold with *italic* inside**\n- [ ] Bread\n  - [ ] Rye\n- [x] Milk\n\n1. Mix\n   - Flour\n2. Bake\n\n#### Four\n5 * 3 * 2, \\*stars\\*\n",
      ).ops,
    ).toEqual(
      joined([
        op("bold italic", { bold: true, italic: true }),
        op(", "),
        op("bold with ", { bold: true }),
        op("italic", { bold: true, italic: true }),
        op(" inside", { bold: true }),
        op("\nBread"),
        op("\n", { list: "unchecked" }),
        op("Rye"),
        op("\n", { list: "unchecked", indent: 1 }),
        op("Milk"),
        op("\n", { list: "checked" }),
        op("\nMix"),
        op("\n", { list: "ordered" }),
        op("Flour"),
        op("\n", { list: "bullet", indent: 1 }),
        op("Bake"),
        op("\n", { list: "ordered" }),
        op("\nFour"),
        op("\n", { header: 3 }),
        op("5 * 3 * 2, *stars*\n"),
      ]),
    );
  });

  it("settles when it goes back and forth", () => {
    for (const [, , markdown] of CASES) {
      const once = deltaToMarkdown(markdownToDelta(markdown).ops);
      expect(deltaToMarkdown(markdownToDelta(once).ops)).toBe(once);
    }
  });
});
