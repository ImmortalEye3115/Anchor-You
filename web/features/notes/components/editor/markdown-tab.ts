const TAB = "    ";
const LIST_ITEM = /^\s*(?:[-*+]|\d{1,9}[.)])(?:\s|$)/;
/** One step of indent at the start of a line. */
const STEP = /^(?: {1,4}|\t)/;

export interface TextEdit {
  from: number;
  to: number;
  insert: string;
  /** The selection afterwards. */
  start: number;
  end: number;
}

/**
 * What Tab or Shift+Tab does to raw Markdown: a list item or several selected
 * lines move as a whole; elsewhere Tab adds spaces at the caret. Null when
 * there is nothing to change.
 */
export function tabEdit(
  text: string,
  start: number,
  end: number,
  isOutdent: boolean,
): TextEdit | null {
  const from = text.lastIndexOf("\n", start - 1) + 1;
  // A selection that ends at the start of a line leaves that line alone.
  const last = end > start && text[end - 1] === "\n" ? end - 1 : end;
  const lineEnd = text.indexOf("\n", last);
  const to = lineEnd < 0 ? text.length : lineEnd;
  const lines = text.slice(from, to).split("\n");

  if (!isOutdent && lines.length === 1 && !LIST_ITEM.test(lines[0])) {
    const insert = " ".repeat(TAB.length - ((start - from) % TAB.length));
    const caret = start + insert.length;
    return { from: start, to: end, insert, start: caret, end: caret };
  }

  let newStart = start;
  let newEnd = end;
  let at = from;
  const moved = lines.map((line) => {
    const cut = isOutdent ? (STEP.exec(line)?.[0].length ?? 0) : 0;
    const added = !isOutdent && line.trim() ? TAB.length : 0;
    // A caret inside the removed spaces stops at the start of the line.
    if (start >= at) newStart += added - Math.min(cut, start - at);
    if (end >= at) newEnd += added - Math.min(cut, end - at);
    at += line.length + 1;
    return (added ? TAB : "") + line.slice(cut);
  });
  const insert = moved.join("\n");
  if (insert === text.slice(from, to)) return null;
  return { from, to, insert, start: newStart, end: newEnd };
}
