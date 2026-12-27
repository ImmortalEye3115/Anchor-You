import Delta from "quill-delta";
import {
  parseStoredContent,
  type QuillDelta,
  type QuillOp,
  stringifyDelta,
} from "./quill";
import { type DeltaLine, deltaToLines } from "./quill-lines";
import type { NoteAttachment } from "./types";

/**
 * A picture or audio file in the text. The note stores it as a plain line of
 * Markdown, which any other Anchor app shows as text; the editor turns that
 * line into an embed and back.
 */
export interface NoteMedia {
  id: string;
  noteId: string;
  name: string;
  size: MediaSize;
}

export const MEDIA_SIZES = ["small", "medium", "full"] as const;
export type MediaSize = (typeof MEDIA_SIZES)[number];

const LINE =
  /^!\[([^\]\n]*)\]\(\/api\/notes\/([\w-]+)\/attachments\/([\w-]+)(?:#(small|full))?\)$/;

export function parseMediaLine(text: string): NoteMedia | null {
  const match = LINE.exec(text);
  if (!match) return null;
  const [, name, noteId, id, size = "medium"] = match;
  return { id, noteId, name, size: size as MediaSize };
}

export function mediaLine({ id, noteId, name, size }: NoteMedia): string {
  const label = name.replace(/[[\]\\\s]+/g, " ").trim();
  const mark = size === "medium" ? "" : `#${size}`;
  return `![${label}](/api/notes/${noteId}/attachments/${id}${mark})`;
}

export const mediaOf = (attachment: NoteAttachment): NoteMedia => ({
  id: attachment.id,
  noteId: attachment.noteId,
  name: attachment.originalFilename,
  size: "medium",
});

const AUDIO = /\.(mp3|wav|m4a|mp4|ogg|opus|aac|webm)$/i;

export const isAudioName = (name: string) => AUDIO.test(name);

/** “[Picture: photo.jpg]”, where the file itself isn’t shown. */
export const mediaLabel = ({ name }: NoteMedia) =>
  `[${isAudioName(name) ? "Audio" : "Picture"}: ${name}]`;

/** The file an editor's box stands for. */
export function mediaOfNode(node: HTMLElement): NoteMedia | null {
  try {
    const media = JSON.parse(node.dataset.media ?? "") as NoteMedia;
    // Reads the line it would be saved as, since a box can be pasted in.
    return parseMediaLine(mediaLine(media));
  } catch {
    return null;
  }
}

/** The file a stored line stands for; null for any other line. */
export function mediaOfLine(line: DeltaLine): NoteMedia | null {
  const isPlain =
    line.contentOps.every(
      (op) => typeof op.insert === "string" && !op.attributes,
    ) &&
    Object.keys(line.newlineOp.attributes ?? {}).every(
      (key) => key === "indent",
    );
  if (!isPlain) return null;
  return parseMediaLine(line.contentOps.map((op) => op.insert).join(""));
}

/**
 * What copied files are as plain text, which clipboard histories show and may
 * be all they keep: their lines when alone, else names among the text. Null
 * without files.
 */
export function textOfMedia(ops: QuillOp[]): string | null {
  if (!ops.some(mediaInOp)) return null;
  const isAlone = ops.every(
    (op) =>
      mediaInOp(op) || (typeof op.insert === "string" && !op.insert.trim()),
  );
  const nameOf = isAlone ? mediaLine : mediaLabel;
  return ops
    .map((op) => {
      const media = mediaInOp(op);
      return media ? `${nameOf(media)}\n` : String(op.insert ?? "");
    })
    .join("")
    .trimEnd();
}

/** The files on the clipboard; null when there is anything else on it. */
export function mediaInClipboard(data: DataTransfer): NoteMedia[] | null {
  const html = data.getData("text/html");
  if (html) return mediaInHtml(html);
  const lines = data
    .getData("text/plain")
    .split(/\r?\n/)
    .filter((line) => line.trim());
  const files = lines.flatMap((line) => parseMediaLine(line.trim()) ?? []);
  return files.length && files.length === lines.length ? files : null;
}

function mediaInHtml(html: string): NoteMedia[] | null {
  if (!html.includes("ql-media")) return null;
  const { body } = new DOMParser().parseFromString(html, "text/html");
  if (body.textContent?.trim() || body.querySelector("img, table")) return null;
  const files = [...body.querySelectorAll<HTMLElement>(".ql-media")].flatMap(
    (node) => mediaOfNode(node) ?? [],
  );
  return files.length ? files : null;
}

export const mediaInOp = (op: QuillOp | undefined): NoteMedia | null => {
  const { insert } = op ?? {};
  return insert && typeof insert === "object" && "media" in insert
    ? (insert.media as NoteMedia)
    : null;
};

/** A stored note as the editor shows it, with its files as embeds. */
export function parseEditorContent(
  content: string | null | undefined,
): QuillDelta {
  const stored = parseStoredContent(content);
  if (!content?.includes("/attachments/")) return stored;
  const out = new Delta();
  let endsInMedia = false;
  for (const line of deltaToLines(stored.ops)) {
    const media = mediaOfLine(line);
    endsInMedia = !!media;
    if (media) {
      out.push({
        insert: { media },
        ...(line.newlineOp.attributes
          ? { attributes: line.newlineOp.attributes }
          : {}),
      });
    } else
      for (const op of [...line.contentOps, line.newlineOp])
        out.push(op as never);
  }
  // The editor's text always ends in a line of its own.
  if (endsInMedia) out.insert("\n");
  return { ops: out.ops as QuillOp[] };
}

export function stringifyEditorContent(delta: QuillDelta): string {
  if (!delta.ops.some(mediaInOp)) return stringifyDelta(delta);
  const out = new Delta();
  for (const op of delta.ops) {
    const media = mediaInOp(op);
    if (media)
      out.insert(mediaLine(media)).insert("\n", op.attributes ?? undefined);
    else out.push(op as never);
  }
  return stringifyDelta(out);
}

export function mediaIdsIn(content: string | null | undefined): Set<string> {
  const ids = new Set<string>();
  if (!content?.includes("/attachments/")) return ids;
  for (const line of deltaToLines(parseStoredContent(content).ops)) {
    const media = mediaOfLine(line);
    if (media) ids.add(media.id);
  }
  return ids;
}

/** Changes the files in a stored note; null takes a file's line out. */
export function mapMediaInContent(
  content: string,
  change: (media: NoteMedia) => NoteMedia | null,
): string {
  const out = new Delta();
  let isChanged = false;
  for (const line of deltaToLines(parseStoredContent(content).ops)) {
    const media = mediaOfLine(line);
    const next = media && change(media);
    if (media && next !== media) isChanged = true;
    if (media && !next) continue;
    if (next) out.insert(mediaLine(next));
    else for (const op of line.contentOps) out.push(op as never);
    out.push(line.newlineOp as never);
  }
  if (!isChanged) return content;
  if (!out.ops.length) out.insert("\n");
  return stringifyDelta(out);
}
