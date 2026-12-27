"use client";

import * as React from "react";
import { contentToMarkdown, markdownToContent } from "../../note-markdown";
import { tabEdit } from "./markdown-tab";

/** Typed in as the person would, so Ctrl+Z takes it back. */
function typeOver(field: HTMLTextAreaElement, insert: string) {
  // The browser's own typing: nothing else keeps the undo history.
  if (document.execCommand(insert ? "insertText" : "delete", false, insert))
    return;
  field.setRangeText(insert);
  field.dispatchEvent(new Event("input", { bubbles: true }));
}

function pressTab(e: React.KeyboardEvent<HTMLTextAreaElement>) {
  if (e.key !== "Tab" || e.ctrlKey || e.altKey || e.metaKey) return;
  if (e.nativeEvent.isComposing) return;
  e.preventDefault();
  const field = e.currentTarget;
  const { value, selectionStart, selectionEnd } = field;
  const edit = tabEdit(value, selectionStart, selectionEnd, e.shiftKey);
  if (!edit) return;
  field.setSelectionRange(edit.from, edit.to);
  typeOver(field, edit.insert);
  field.setSelectionRange(edit.start, edit.end);
}

/** The note's text as raw Markdown; it is still stored with its formatting. */
export function MarkdownEditor({
  value,
  onChange,
  readOnly,
}: {
  value: string;
  onChange: (content: string) => void;
  readOnly: boolean;
}) {
  const field = React.useRef<HTMLTextAreaElement>(null);
  const [text, setText] = React.useState(() => contentToMarkdown(value));
  const [shownValue, setShownValue] = React.useState(value);
  // What this text was read from, so an untouched note stays as it was.
  const [source, setSource] = React.useState({ value, text });

  // The note was changed elsewhere.
  if (value !== shownValue) {
    const next = contentToMarkdown(value);
    setShownValue(value);
    setSource({ value, text: next });
    if (next !== text) setText(next);
  }

  // biome-ignore lint/correctness/useExhaustiveDependencies: the height follows the text
  React.useLayoutEffect(() => {
    const el = field.current;
    if (!el || CSS.supports("field-sizing", "content")) return;
    const scroller = el.closest(".ed-scroll");
    const top = scroller?.scrollTop ?? 0;
    el.style.height = "auto";
    el.style.height = `${el.scrollHeight}px`;
    if (scroller) scroller.scrollTop = top;
  }, [text]);

  React.useEffect(() => {
    if (!readOnly) field.current?.focus({ preventScroll: true });
  }, [readOnly]);

  return (
    <textarea
      ref={field}
      className="md-field"
      aria-label="Note text as Markdown"
      placeholder="Write in Markdown"
      value={text}
      readOnly={readOnly}
      rows={6}
      spellCheck={false}
      autoCapitalize="sentences"
      autoCorrect="off"
      onKeyDown={readOnly ? undefined : pressTab}
      onChange={(e) => {
        const next = e.target.value;
        const content =
          next === source.text ? source.value : markdownToContent(next);
        setText(next);
        setShownValue(content);
        onChange(content);
      }}
    />
  );
}
