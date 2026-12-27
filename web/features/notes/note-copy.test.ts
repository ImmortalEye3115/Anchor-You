import { describe, expect, it } from "vitest";
import { fileNameOf, noteToMarkdown, noteToText } from "./note-copy";
import type { NoteAttachment } from "./types";

const file = (id: string, name: string) =>
  ({
    id,
    noteId: "n1",
    originalFilename: name,
    type: /\.(jpg|png)$/i.test(name) ? "image" : "audio",
  }) as NoteAttachment;
const line = (id: string, name: string) =>
  `![${name}](/api/notes/n1/attachments/${id}#small)`;
const stored = (...ops: unknown[]) => JSON.stringify({ ops });
const item = (text: string, list: string, indent?: number) => [
  { insert: text },
  { insert: "\n", attributes: { list, ...(indent ? { indent } : {}) } },
];

describe("noteToText", () => {
  it("keeps lists, numbers and indents readable", () => {
    const content = stored(
      ...item("Milk", "checked"),
      ...item("Eggs", "unchecked"),
      { insert: "Then\n" },
      ...item("First", "ordered"),
      ...item("Inner", "ordered", 1),
      ...item("Dot", "bullet", 2),
      ...item("Second", "ordered"),
      { insert: "Said" },
      { insert: "\n", attributes: { blockquote: true } },
    );
    expect(noteToText({ title: " Shop ", content, files: [] })).toBe(
      [
        "Shop",
        "",
        "☑ Milk",
        "☐ Eggs",
        "Then",
        "1. First",
        "    a. Inner",
        "        • Dot",
        "2. Second",
        "> Said",
      ].join("\n"),
    );
  });

  it("puts a link's address after its words, once", () => {
    const link = "https://example.com/a";
    const content = stored(
      { insert: "See " },
      { insert: "the ", attributes: { link } },
      { insert: "site", attributes: { link, bold: true } },
      { insert: " or " },
      { insert: link, attributes: { link } },
      { insert: " or " },
      { insert: "me@a.b", attributes: { link: "mailto:me@a.b" } },
      { insert: "\n" },
    );
    expect(noteToText({ title: "", content, files: [] })).toBe(
      `See the site (${link}) or ${link} or me@a.b`,
    );
  });

  it("names files where they are, and the others under the text", () => {
    const content = stored({
      insert: `Before\n${line("a", "a.jpg")}\nAfter\n`,
    });
    const files = [file("a", "a.jpg"), file("b", "memo.m4a")];
    expect(noteToText({ title: "", content, files })).toBe(
      "Before\n[Picture: a.jpg]\nAfter\n\n[Audio: memo.m4a]",
    );
  });

  it("is only the title for an empty note", () => {
    expect(noteToText({ title: "Hi", content: "", files: [] })).toBe("Hi");
  });
});

describe("noteToMarkdown", () => {
  it("points at the files that go along", () => {
    const content = stored(
      { insert: "Bold", attributes: { bold: true } },
      { insert: `\n${line("a", "My photo.JPG")}\nAfter\n` },
    );
    const files = [
      file("a", "My photo.JPG"),
      file("b", "my photo.jpg"),
      file("c", "memo.m4a"),
    ];
    const copy = noteToMarkdown({ title: "a/b: Trip", content, files });
    expect(copy.name).toBe("a b Trip");
    expect(copy.files.map(({ path }) => path)).toEqual([
      "attachments/a b Trip/My photo.jpg",
      "attachments/a b Trip/my photo (2).jpg",
      "attachments/a b Trip/memo.m4a",
    ]);
    const at = "attachments/a%20b%20Trip";
    expect(copy.markdown).toBe(
      [
        "**Bold**",
        `![My photo.jpg](${at}/My%20photo.jpg)`,
        "After",
        "",
        `![my photo (2).jpg](${at}/my%20photo%20%282%29.jpg)`,
        `[memo.m4a](${at}/memo.m4a)`,
        "",
      ].join("\n"),
    );
  });
});

describe("fileNameOf", () => {
  it.each([
    ["", "Untitled"],
    ["CON", "CON note"],
    ["what? *now*", "what now"],
    ["..hidden. ", "hidden"],
  ])("%j becomes %j", (title, name) => {
    expect(fileNameOf(title)).toBe(name);
  });
});
