/**
 * Where to put lines so that they stand alone: before the line that `index`
 * starts, else under the line it is in.
 */
export function linesAt(text: string, index: number, lines: string[]) {
  const block = lines.join("\n");
  const at = Math.min(index, text.length);
  const isAtStart = at === 0 || text[at - 1] === "\n";
  const lineEnd = text.indexOf("\n", at);
  const end = lineEnd < 0 ? text.length : lineEnd;
  if (isAtStart)
    // A blank line at the end takes them itself.
    return { at, insert: at === text.length ? block : `${block}\n` };
  return { at: end, insert: `\n${block}` };
}

/** Moves a position along with a change around it. */
export function follow(index: number, before: string, after: string): number {
  let same = 0;
  const most = Math.min(before.length, after.length);
  while (same < most && before[same] === after[same]) same++;
  if (index <= same) return index;
  return Math.max(same, index + after.length - before.length);
}

/** Start and vertical span of every line, however it wraps. */
function measureLines(field: HTMLTextAreaElement) {
  const box = field.getBoundingClientRect();
  const style = getComputedStyle(field);
  const copy = document.createElement("div");
  for (const name of [
    "font-family",
    "font-size",
    "font-weight",
    "letter-spacing",
    "line-height",
    "tab-size",
    "overflow-wrap",
    "word-break",
    "padding",
    "box-sizing",
  ])
    copy.style.setProperty(name, style.getPropertyValue(name));
  Object.assign(copy.style, {
    position: "fixed",
    top: "0",
    left: "0",
    width: `${box.width}px`,
    visibility: "hidden",
    whiteSpace: "pre-wrap",
  });
  copy.append(
    ...field.value.split("\n").map((line) => {
      const row = document.createElement("div");
      row.textContent = line || "\u200b";
      return row;
    }),
  );
  document.body.append(copy);
  let start = 0;
  const lines = field.value.split("\n").map((line, i) => {
    const { top, bottom } = copy.children[i].getBoundingClientRect();
    const span = { start, top: box.top + top, bottom: box.top + bottom };
    start += line.length + 1;
    return span;
  });
  copy.remove();
  return lines;
}

/** The gap between two lines nearest to a point; null off the text. */
export function markdownGapAt(
  field: HTMLTextAreaElement,
  x: number,
  y: number,
) {
  const box = field.getBoundingClientRect();
  if (x < box.left - 24 || x > box.right + 24 || y < box.top - 8) return null;
  const lines = measureLines(field);
  const next = lines.find(({ top, bottom }) => y < (top + bottom) / 2);
  if (next) return { index: next.start, y: next.top };
  return { index: field.value.length, y: lines[lines.length - 1].bottom };
}
