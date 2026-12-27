import { describe, expect, it } from "vitest";
import {
  mapMediaInContent,
  mediaIdsIn,
  mediaLine,
  type NoteMedia,
  parseEditorContent,
  parseMediaLine,
  stringifyEditorContent,
  textOfMedia,
} from "./note-media";

const media: NoteMedia = {
  id: "a-1",
  noteId: "n-1",
  name: "photo.jpg",
  size: "medium",
};
const LINE = "![photo.jpg](/api/notes/n-1/attachments/a-1)";
const stored = (ops: unknown[]) => JSON.stringify({ ops });

describe("files in the text", () => {
  it("are plain lines of Markdown", () => {
    expect(mediaLine(media)).toBe(LINE);
    expect(parseMediaLine(LINE)).toEqual(media);
    const full = { ...media, size: "full" as const };
    expect(parseMediaLine(mediaLine(full))).toEqual(full);
    expect(parseMediaLine(mediaLine({ ...media, name: "a [1].jpg" }))).toEqual({
      ...media,
      name: "a 1 .jpg",
    });
    expect(parseMediaLine("![cat](https://a.test/cat.png)")).toBeNull();
    expect(parseMediaLine(`see ${LINE}`)).toBeNull();
  });

  it("become embeds in the editor and lines again when saved", () => {
    const content = stored([
      { insert: `Hello\n${LINE}` },
      { insert: "\n", attributes: { indent: 2 } },
      { insert: "Bye\n" },
    ]);
    const delta = parseEditorContent(content);
    expect(delta.ops).toEqual([
      { insert: "Hello\n" },
      { insert: { media }, attributes: { indent: 2 } },
      { insert: "Bye\n" },
    ]);
    expect(stringifyEditorContent(delta)).toBe(content);
  });

  it("keep a line under them to type on", () => {
    const delta = parseEditorContent(stored([{ insert: `${LINE}\n` }]));
    expect(delta.ops).toEqual([{ insert: { media } }, { insert: "\n" }]);
    const saved = stringifyEditorContent(delta);
    expect(stringifyEditorContent(parseEditorContent(saved))).toBe(saved);
  });

  it("stay text in a list, a code block or with formatting", () => {
    for (const ops of [
      [{ insert: LINE }, { insert: "\n", attributes: { list: "bullet" } }],
      [{ insert: LINE }, { insert: "\n", attributes: { "code-block": true } }],
      [{ insert: LINE, attributes: { bold: true } }, { insert: "\n" }],
    ])
      expect(parseEditorContent(stored(ops)).ops).toEqual(ops);
  });

  it("can be found, changed and taken out", () => {
    const content = stored([{ insert: `a\n${LINE}\nb\n` }]);
    expect([...mediaIdsIn(content)]).toEqual(["a-1"]);
    expect(mapMediaInContent(content, () => null)).toBe(
      stored([{ insert: "a\nb\n" }]),
    );
    expect(mapMediaInContent(content, (one) => ({ ...one, id: "z" }))).toBe(
      stored([{ insert: `a\n${LINE.replace("a-1", "z")}\nb\n` }]),
    );
    expect(mapMediaInContent(content, (one) => one)).toBe(content);
  });
});

describe("copied files as plain text", () => {
  it("keeps a file's own line, or its name among text", () => {
    const file = { insert: { media } };
    expect(textOfMedia([{ insert: "text\n" }])).toBeNull();
    expect(parseMediaLine(textOfMedia([file]) ?? "")).toEqual(media);
    expect(textOfMedia([{ insert: "Hi\n" }, file, { insert: "there\n" }])).toBe(
      `Hi\n[Picture: ${media.name}]\nthere`,
    );
  });
});
