import { describe, expect, it } from "vitest";
import { tabEdit } from "./markdown-tab";

/** `|` marks the caret, or both ends of the selection. */
function press(marked: string, isOutdent = false) {
  const start = marked.indexOf("|");
  const second = marked.indexOf("|", start + 1);
  const text = marked.replaceAll("|", "");
  const end = second < 0 ? start : second - 1;
  const edit = tabEdit(text, start, end, isOutdent);
  if (!edit) return marked;
  const after = text.slice(0, edit.from) + edit.insert + text.slice(edit.to);
  return edit.start === edit.end
    ? `${after.slice(0, edit.start)}|${after.slice(edit.start)}`
    : `${after.slice(0, edit.start)}|${after.slice(edit.start, edit.end)}|${after.slice(edit.end)}`;
}

describe("Tab in Markdown", () => {
  it.each([
    ["|", "    |"],
    ["ab|cd", "ab  |cd"],
    ["one\ntwo |three", "one\ntwo     |three"],
    ["a|bc|d", "a   |d"],
    ["- milk|", "    - milk|"],
    ["- mi|lk", "    - mi|lk"],
    ["1. one\n2. |two", "1. one\n    2. |two"],
    ["- [ ] |", "    - [ ] |"],
    ["|one\n\ntwo|", "    |one\n\n    two|"],
    ["|one\ntwo\n|three", "    |one\n    two\n|three"],
  ])("indents %j", (before, after) => {
    expect(press(before)).toBe(after);
  });

  it.each([
    ["    - milk|", "- milk|"],
    ["      te|xt", "  te|xt"],
    ["\ttext|", "text|"],
    ["  | text", "|text"],
    ["|    one\n  two|", "|one\ntwo|"],
    ["text|", "text|"],
  ])("outdents %j", (before, after) => {
    expect(press(before, true)).toBe(after);
  });
});
