import Delta from "quill-delta";
import {
  MEDIA_SIZES,
  type MediaSize,
  mediaInOp,
  type NoteMedia,
} from "../../note-media";
import {
  isMediaLine,
  type QuillDelta,
  type QuillInstance,
  type QuillLine,
  type QuillOp,
} from "../../quill";

const clearing = (formats: Record<string, unknown>) =>
  Object.fromEntries(Object.keys(formats).map((key) => [key, null]));

const isCode = (line: QuillLine | null) => !!line?.formats()["code-block"];

/**
 * Puts files in the text, each on a line of its own: before the line when
 * `index` is at its start, else under it. The caret goes after them.
 */
export function insertMedia(
  quill: QuillInstance,
  index: number,
  files: NoteMedia[],
) {
  const insertion = insertionOf(
    quill,
    index,
    files.map((media) => ({ insert: { media } })),
  );
  if (!insertion) return;
  quill.history.cutoff();
  quill.updateContents(insertion.delta, "user");
  quill.history.cutoff();
  quill.setSelection(insertion.caret, 0, "user");
}

/** Takes the file at `from` to the gap at `to`, in one step to undo. */
export function moveMedia(quill: QuillInstance, from: number, to: number) {
  if (to === from || to === from + 1) return;
  const [op] = quill.getContents(from, 1).ops;
  if (!mediaInOp(op)) return;
  const insertion = insertionOf(quill, to, [op]);
  if (!insertion) return;
  const added = new Delta(insertion.delta.ops as never);
  const removed = new Delta().retain(from).delete(1);
  const moved = added.compose(added.transform(removed));
  quill.history.cutoff();
  quill.updateContents({ ops: moved.ops as QuillOp[] }, "user");
  quill.history.cutoff();
  const at = insertion.caret - 1;
  quill.setSelection(from < to ? at - 1 : at, 1, "user");
}

function insertionOf(
  quill: QuillInstance,
  index: number,
  embeds: QuillOp[],
): { delta: QuillDelta; caret: number } | null {
  const length = quill.getLength();
  const at = Math.min(index, length - 1);
  const [found, offset] = quill.getLine(at);
  if (!found || !embeds.length) return null;
  let line: QuillLine = found;
  let start = at - offset;
  let isAfter = index >= length || offset > 0;
  // A code block stays in one piece.
  if (isCode(line) && start > 0 && isCode(quill.getLine(start - 1)[0]))
    isAfter = true;
  if (isAfter && isCode(line))
    for (;;) {
      const end: number = start + line.length();
      const [next]: [QuillLine | null, number] =
        end < length ? quill.getLine(end) : [null, 0];
      if (!next || !isCode(next)) break;
      line = next;
      start = end;
    }
  const end = start + line.length();
  const ops: QuillOp[] = [];
  let caret: number;
  if (!isAfter) {
    ops.push({ retain: start }, ...embeds);
    caret = start + embeds.length;
  } else if (end < length) {
    ops.push({ retain: end }, ...embeds);
    caret = end + embeds.length;
  } else {
    // Under the last line there is none yet; its own line break moves down.
    const formats = line.formats();
    ops.push(
      { retain: end - 1 },
      { insert: "\n", attributes: formats },
      ...embeds,
      { retain: 1, attributes: clearing(formats) },
    );
    caret = end + embeds.length;
  }
  return { delta: { ops: ops.filter((op) => op.retain !== 0) }, caret };
}

/** Where the files of the text with this id are. */
function indexesOf(contents: QuillDelta, id: string): number[] {
  const indexes: number[] = [];
  let at = 0;
  for (const op of contents.ops) {
    if (mediaInOp(op)?.id === id) indexes.push(at);
    at += typeof op.insert === "string" ? op.insert.length : 1;
  }
  return indexes;
}

/** Null when the file isn't in the text. */
export function buildRemoveMediaDelta(
  contents: QuillDelta,
  id: string,
): QuillDelta | null {
  const indexes = indexesOf(contents, id);
  if (!indexes.length) return null;
  const ops: QuillOp[] = [];
  let at = 0;
  for (const index of indexes) {
    if (index > at) ops.push({ retain: index - at });
    ops.push({ delete: 1 });
    at = index + 1;
  }
  return { ops };
}

export function resizeMedia(
  quill: QuillInstance,
  index: number,
  size: MediaSize,
) {
  const [op] = quill.getContents(index, 1).ops;
  const media = mediaInOp(op);
  if (!media || !MEDIA_SIZES.includes(size)) return;
  quill.history.cutoff();
  quill.updateContents(
    {
      ops: [
        ...(index ? [{ retain: index }] : []),
        {
          insert: { media: { ...media, size } },
          ...(op.attributes ? { attributes: op.attributes } : {}),
        },
        { delete: 1 },
      ],
    },
    "user",
  );
  quill.history.cutoff();
  quill.setSelection(index, 1, "user");
}

/** The gap between two lines nearest to a point; null off the text. */
export function gapAt(
  quill: QuillInstance,
  x: number,
  y: number,
): { index: number; y: number } | null {
  const box = quill.root.getBoundingClientRect();
  if (x < box.left - 24 || x > box.right + 24) return null;
  // Anywhere below the text is its end.
  if (y < box.top - 8) return null;
  // Lines are in order from top to bottom, so half of them can go each time.
  let low = 0;
  let high = quill.getLength() - 1;
  while (low < high) {
    const middle = (low + high) >> 1;
    const [line, offset] = quill.getLine(middle);
    if (!line) return null;
    const rect = line.domNode.getBoundingClientRect();
    const start = middle - offset;
    if (y >= rect.bottom) low = start + line.length();
    else if (y < rect.top) high = Math.max(start - 1, low);
    else {
      low = start;
      break;
    }
  }
  const last = quill.getLength() - 1;
  let [line, offset] = quill.getLine(Math.min(low, last));
  if (!line) return null;
  let start = Math.min(low, last) - offset;
  const rect = line.domNode.getBoundingClientRect();
  let isAfter = y > rect.top + rect.height / 2;
  if (isCode(line)) {
    const block = line.domNode.parentElement?.getBoundingClientRect() ?? rect;
    isAfter = y > block.top + block.height / 2;
    while (isCode(line)) {
      const next: number = isAfter ? start + line.length() : start - 1;
      const [other]: [QuillLine | null, number] =
        next >= 0 && next <= last ? quill.getLine(next) : [null, 0];
      if (!other || !isCode(other)) break;
      line = other;
      start = isAfter ? next : next - other.length() + 1;
    }
    return {
      index: isAfter ? start + line.length() : start,
      y: isAfter ? block.bottom + 4 : block.top - 4,
    };
  }
  offset = isAfter ? line.length() : 0;
  return { index: start + offset, y: isAfter ? rect.bottom + 3 : rect.top - 3 };
}

export const isMediaAt = (quill: QuillInstance, index: number) =>
  isMediaLine(quill.getLine(index)[0]);
