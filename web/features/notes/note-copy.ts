import { deltaToBlocks, type InlineRun, type NoteBlock } from "./note-blocks";
import { deltaToMarkdown } from "./note-markdown";
import { mediaIdsIn, mediaLabel, mediaOf } from "./note-media";
import { parseStoredContent } from "./quill";
import { hasTitle } from "./title";
import type { NoteAttachment } from "./types";

export type CopyFormat = "copy" | "text" | "markdown" | "pdf";

/** A note as it is on screen, to be sent somewhere else. */
export interface NoteCopy {
  title: string;
  content: string;
  files: NoteAttachment[];
}

/** The files that aren't in the text, which go under it. */
export function filesUnderText({ content, files }: NoteCopy) {
  const used = mediaIdsIn(content);
  return files.filter((file) => !used.has(file.id));
}

// ============================================================================
// Plain text
// ============================================================================

const INDENT = "    ";

/** “the site (https://example.com)”, or the address alone where it is shown. */
function plainRuns(runs: InlineRun[]): string {
  let out = "";
  for (let i = 0; i < runs.length; ) {
    const { link } = runs[i];
    let text = "";
    for (; i < runs.length && runs[i].link === link; i++) text += runs[i].text;
    const address = link?.replace(/^mailto:/, "");
    out +=
      address && text.trim() && !text.includes(address)
        ? `${text.trimEnd()} (${address})${text.slice(text.trimEnd().length)}`
        : text;
  }
  return out;
}

function plainBlock(block: NoteBlock): string {
  const text = plainRuns(block.runs);
  const pad = INDENT.repeat(block.level);
  switch (block.type) {
    case "check":
      return `${pad}${block.done ? "☑" : "☐"} ${text}`;
    case "bullet":
      return `${pad}• ${text}`;
    case "ordered":
      return `${pad}${block.marker} ${text}`;
    case "quote":
      return `> ${text}`;
    default:
      return pad + text;
  }
}

export function noteToText(note: NoteCopy): string {
  const body = deltaToBlocks(note.content)
    .map(plainBlock)
    .join("\n")
    .replace(/^\n+/, "")
    .trimEnd();
  const under = filesUnderText(note).map((file) => mediaLabel(mediaOf(file)));
  return [hasTitle(note.title) ? note.title.trim() : "", body, under.join("\n")]
    .filter(Boolean)
    .join("\n\n");
}

// ============================================================================
// Markdown, laid out like the server's Markdown export
// ============================================================================

const MAX_NAME_LENGTH = 100;
// biome-ignore lint/suspicious/noControlCharactersInRegex: not allowed in file names
const ILLEGAL = /[\\/:*?"<>|\x00-\x1f\x7f]/g;
const WINDOWS_RESERVED = /^(con|prn|aux|nul|com[1-9]|lpt[1-9])$/i;

/** A title as a file name that every system takes. */
export function fileNameOf(title: string): string {
  const clean = title
    .normalize("NFC")
    .replace(ILLEGAL, " ")
    .replace(/\s+/g, " ")
    .trim()
    .replace(/^\.+/, "");
  const name = [...clean]
    .slice(0, MAX_NAME_LENGTH)
    .join("")
    .replace(/[. ]+$/, "");
  if (!name) return "Untitled";
  return WINDOWS_RESERVED.test(name) ? `${name} note` : name;
}

const linkTarget = (path: string) =>
  path.replace(
    /[ ()<>#?%[\]]/g,
    (char) =>
      `%${char.charCodeAt(0).toString(16).toUpperCase().padStart(2, "0")}`,
  );

export interface MarkdownCopy {
  name: string;
  markdown: string;
  /** The note's files, and where the text looks for them. */
  files: { file: NoteAttachment; path: string }[];
}

export function noteToMarkdown(note: NoteCopy): MarkdownCopy {
  const name = fileNameOf(note.title);
  const taken = new Set<string>();
  const references = new Map<string, string>();
  const files = note.files.map((file) => {
    const dot = file.originalFilename.lastIndexOf(".");
    const end = dot > 0 ? dot : file.originalFilename.length;
    const stem = fileNameOf(file.originalFilename.slice(0, end));
    const extension = file.originalFilename.slice(end).toLowerCase();
    let filename = stem + extension;
    for (let i = 2; taken.has(filename.toLowerCase()); i++)
      filename = `${stem} (${i})${extension}`;
    taken.add(filename.toLowerCase());
    const path = `attachments/${name}/${filename}`;
    const link = `[${filename}](${linkTarget(path)})`;
    references.set(file.id, file.type === "image" ? `!${link}` : link);
    return { file, path };
  });
  const body = deltaToMarkdown(
    parseStoredContent(note.content).ops,
    (media) => references.get(media.id) ?? mediaLabel(media),
  );
  const under = filesUnderText(note).map((file) => references.get(file.id));
  const markdown = [body, under.join("\n")].filter(Boolean).join("\n\n");
  return { name, markdown: `${markdown}\n`, files };
}
