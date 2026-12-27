import Delta from "quill-delta";
import { HIGHLIGHTS } from "@/lib/design/tokens";
import {
  mediaLine,
  mediaOfLine,
  type NoteMedia,
  parseMediaLine,
} from "./note-media";
import {
  parseStoredContent,
  type QuillDelta,
  type QuillOp,
  stringifyDelta,
} from "./quill";
import {
  type DeltaLine,
  deltaToLines,
  getLineText,
  indentOf,
  MAX_LIST_INDENT,
} from "./quill-lines";

/**
 * Markdown mode. The same rules as the mobile app's delta_to_markdown.dart and
 * markdown_to_delta.dart: code spans, rules, tables, images and bare links
 * stay as typed, so a note can go to Markdown and back without losing text.
 */

type Attributes = Record<string, unknown>;

// ============================================================================
// To Markdown
// ============================================================================

const INDENT = "    ";
const RULE_TEXT = /^-{3,}$/;
const ALPHANUMERIC = /[\p{L}\p{N}]/u;
const TAG_START = /[A-Za-z/]/;
const ENTITY = /&(#\d{1,7}|#[xX][0-9a-fA-F]{1,6}|[a-zA-Z]{2,31});/y;
const LINK_START = /\[[^\]]*\]\(/y;
const BACKTICKS = /`+/y;
const PLAIN_URL = /^https?:\/\/[^\s<>()*_`~=\\]*[A-Za-z0-9/]$/;

/** Line starts a Markdown reader would take as a block marker. */
const BLOCK_START =
  /^(?:#{1,6}(?:\s|$)|[-+](?:\s|$)|\d{1,9}[.)](?:\s|$)|>|-{2,}\s*$|=+\s*$|\[[ xX]\](?:\s|$)|```|~~~)/;

function matchAt(pattern: RegExp, text: string, index: number) {
  pattern.lastIndex = index;
  return pattern.exec(text);
}

const isCodeLine = (line: DeltaLine) =>
  !!line.newlineOp.attributes?.["code-block"];

const listIndent = (line: DeltaLine) =>
  Math.max(0, Math.min(indentOf(line), MAX_LIST_INDENT));

export function deltaToMarkdown(
  ops: QuillOp[],
  /** What to write for a file in the text; its stored line if missing. */
  referenceTo: (media: NoteMedia) => string = mediaLine,
): string {
  const lines = deltaToLines(ops);
  const out: string[] = [];
  const counters = new Map<number, number>();
  for (let i = 0; i < lines.length; ) {
    if (isCodeLine(lines[i])) {
      const block: string[] = [];
      for (; i < lines.length && isCodeLine(lines[i]); i++)
        block.push(getLineText(lines[i]));
      const longest = Math.max(
        0,
        ...(block.join("\n").match(/`+/g) ?? []).map((run) => run.length),
      );
      const fence = "`".repeat(Math.max(3, longest + 1));
      out.push(fence, ...block, fence);
      counters.clear();
      continue;
    }
    const line = lines[i++];
    const media = mediaOfLine(line);
    if (media) {
      counters.clear();
      out.push(INDENT.repeat(listIndent(line)) + referenceTo(media));
      continue;
    }
    const prefix = prefixOf(line, counters);
    const text = renderInline(line.contentOps);
    const isRule =
      !prefix && RULE_TEXT.test(text) && (!out.length || !out[out.length - 1]);
    out.push(`${prefix}${isRule ? text : escapeStart(text)}`.trimEnd());
  }
  return out.join("\n").trimEnd();
}

function prefixOf(line: DeltaLine, counters: Map<number, number>): string {
  const attributes = line.newlineOp.attributes ?? {};
  const { list, header } = attributes;
  const indent = listIndent(line);
  if (list == null) counters.clear();
  // A shallower item ends the deeper runs.
  else
    for (const level of [...counters.keys()])
      if (level > indent) counters.delete(level);
  if (typeof header === "number" && header >= 1)
    return `${"#".repeat(Math.min(header, 3))} `;
  const pad = INDENT.repeat(indent);
  switch (list) {
    case "bullet":
      return `${pad}- `;
    case "ordered": {
      const count = (counters.get(indent) ?? 0) + 1;
      counters.set(indent, count);
      return `${pad}${count}. `;
    }
    case "checked":
      return `${pad}- [x] `;
    case "unchecked":
      return `${pad}- [ ] `;
  }
  return attributes.blockquote ? "> " : "";
}

function escapeStart(line: string): string {
  const text = line.trimStart();
  if (!BLOCK_START.test(text)) return line;
  const space = line.slice(0, line.length - text.length);
  // "\1." isn't an escape; the dot has to carry it.
  const digits = /^\d*/.exec(text)?.[0] ?? "";
  return `${space}${digits}\\${text.slice(digits.length)}`;
}

interface Marks {
  bold: boolean;
  italic: boolean;
  underline: boolean;
  strike: boolean;
  highlight: string | null;
  link: string | null;
}

const isHighlight = (name: unknown): name is string =>
  (HIGHLIGHTS as readonly unknown[]).includes(name);

function marksOf(attributes: Attributes = {}): Marks {
  const { highlight, link } = attributes;
  return {
    bold: attributes.bold === true,
    italic: attributes.italic === true,
    underline: attributes.underline === true,
    strike: attributes.strike === true,
    highlight: isHighlight(highlight) ? highlight : highlight ? "yellow" : null,
    link: typeof link === "string" ? link : null,
  };
}

const sameMarks = (a: Marks, b: Marks) =>
  (Object.keys(a) as (keyof Marks)[]).every((key) => a[key] === b[key]);

function renderInline(ops: QuillOp[]): string {
  const runs: { text: string; marks: Marks }[] = [];
  for (const op of ops) {
    if (typeof op.insert !== "string") continue;
    const marks = marksOf(op.attributes);
    const last = runs[runs.length - 1];
    if (last && sameMarks(last.marks, marks)) last.text += op.insert;
    else runs.push({ text: op.insert, marks });
  }
  let out = "";
  for (let i = 0; i < runs.length; ) {
    const { highlight } = runs[i].marks;
    let inner = "";
    for (; i < runs.length && runs[i].marks.highlight === highlight; i++)
      inner += applyMarks(runs[i].text, runs[i].marks, runs[i + 1]?.text ?? "");
    if (!highlight) out += inner;
    else
      out += wrapCore(inner, (core) =>
        highlight === "yellow"
          ? `==${core}==`
          : `<mark data-color="${highlight}">${core}</mark>`,
      );
  }
  return out;
}

/** Markdown delimiters must hug the words. */
function wrapCore(text: string, wrap: (core: string) => string): string {
  const core = text.trim();
  if (!core) return text;
  const start = text.indexOf(core);
  return text.slice(0, start) + wrap(core) + text.slice(start + core.length);
}

function applyMarks(text: string, marks: Marks, next: string): string {
  return wrapCore(text, (core) => {
    const { link } = marks;
    const isBare =
      link === core &&
      !marks.highlight &&
      PLAIN_URL.test(core) &&
      (!next || next.startsWith(" ") || text.endsWith(" "));
    let out = isBare ? core : escapeInline(core);
    if (marks.italic) out = `*${out}*`;
    if (marks.bold) out = `**${out}**`;
    if (marks.underline) out = `<u>${out}</u>`;
    if (marks.strike) out = `~~${out}~~`;
    if (!link || isBare) return out;
    const target = /[\s()]/.test(link)
      ? `<${link.replace(/[<>]/g, "")}>`
      : link;
    return `[${out}](${target})`;
  });
}

/** Escapes what a Markdown reader would take as formatting. */
function escapeInline(text: string): string {
  let out = "";
  for (let i = 0; i < text.length; i++) {
    const char = text[i];
    const previous = text[i - 1] ?? "";
    const next = text[i + 1] ?? "";
    if (char === "`") {
      // A code span is kept as typed, with its backticks.
      const run = matchAt(BACKTICKS, text, i)?.[0] ?? char;
      const close = text.indexOf(run, i + run.length);
      if (close !== -1) {
        out += text.slice(i, close + run.length);
        i = close + run.length - 1;
      } else {
        out += "\\`".repeat(run.length);
        i += run.length - 1;
      }
    } else if (char === "\\" || char === "*") out += `\\${char}`;
    else if (char === "~" && next === "~") {
      out += "\\~\\~";
      i++;
    } else if (
      char === "=" &&
      (!previous || !next || next === "=" || previous === "=")
    )
      out += "\\=";
    else if (char === "<" && TAG_START.test(next)) out += "\\<";
    else if (char === "&" && matchAt(ENTITY, text, i)) out += "\\&";
    else if (char === "[" && previous !== "!" && matchAt(LINK_START, text, i))
      out += "\\[";
    else if (char === "_")
      out +=
        ALPHANUMERIC.test(previous) && ALPHANUMERIC.test(next) ? "_" : "\\_";
    else out += char;
  }
  return out;
}

// ============================================================================
// From Markdown
// ============================================================================

const FENCE = /^ {0,3}(`{3,}|~{3,})(.*)$/;
const HEADING = /^ {0,3}(#{1,6})(?:[ \t]+(.*?))?[ \t]*#*[ \t]*$/;
const UNDERLINE = /^ {0,3}(=+|-+)[ \t]*$/;
const RULE = /^ {0,3}(?:(?:\*[ \t]*){3,}|(?:-[ \t]*){3,}|(?:_[ \t]*){3,})$/;
const QUOTE = /^ {0,3}(?:>[ \t]?)+/;
const LIST_ITEM = /^([ \t]*)([-*+]|\d{1,9}[.)])([ \t]+|$)(.*)$/;
const TASK = /^\[([ xX])\](?:[ \t]+|$)(.*)$/;

interface ParsedLine {
  ops: QuillOp[];
  attributes: Attributes;
}

interface ListLevel {
  column: number;
  contentColumn: number;
}

const leadingSpace = (line: string) => line.length - line.trimStart().length;

function widthOf(space: string): number {
  let width = 0;
  for (const char of space) width += char === "\t" ? 4 - (width % 4) : 1;
  return width;
}

/** At most one deeper than the item above, as the editor allows. */
function levelOf(
  levels: ListLevel[],
  width: number,
  previous: ParsedLine | undefined,
): number {
  while (levels.length && width < levels[levels.length - 1].column)
    levels.pop();
  let level = levels.length;
  if (levels.length && width < levels[levels.length - 1].column + 2) level--;
  const previousLevel = previous?.attributes.list
    ? ((previous.attributes.indent as number | undefined) ?? 0)
    : -1;
  return Math.max(0, Math.min(level, previousLevel + 1, MAX_LIST_INDENT));
}

export function markdownToDelta(markdown: string): QuillDelta {
  const lines = markdown.split(/\r\n|\r|\n/);
  if (!lines[lines.length - 1]) lines.pop();

  const out: ParsedLine[] = [];
  const levels: ListLevel[] = [];
  let fence: { char: string; length: number; indent: number } | null = null;
  let blanks = 0;
  let isAfterParagraph = false;

  const add = (ops: QuillOp[], attributes: Attributes = {}) => {
    for (; blanks > 0; blanks--) out.push({ ops: [], attributes: {} });
    out.push({ ops, attributes });
    isAfterParagraph = false;
  };

  for (const raw of lines) {
    const mark = FENCE.exec(raw);
    if (fence) {
      if (
        mark &&
        mark[1][0] === fence.char &&
        mark[1].length >= fence.length &&
        !mark[2].trim()
      ) {
        fence = null;
        continue;
      }
      const text = raw.slice(Math.min(fence.indent, leadingSpace(raw)));
      add(text ? [{ insert: text }] : [], { "code-block": true });
      continue;
    }
    if (mark && !(mark[1][0] === "`" && mark[2].includes("`"))) {
      for (; blanks > 0; blanks--) out.push({ ops: [], attributes: {} });
      fence = {
        char: mark[1][0],
        length: mark[1].length,
        indent: leadingSpace(raw),
      };
      levels.length = 0;
      isAfterParagraph = false;
      continue;
    }

    if (!raw.trim()) {
      blanks++;
      isAfterParagraph = false;
      continue;
    }

    const width = widthOf(raw.slice(0, leadingSpace(raw)));
    if (parseMediaLine(raw.trim())) {
      levels.length = 0;
      const indent = Math.min(Math.floor(width / 4), MAX_LIST_INDENT);
      add([{ insert: raw.trim() }], indent ? { indent } : {});
      continue;
    }

    const item = LIST_ITEM.exec(raw);
    if (
      levels.length &&
      !blanks &&
      !item &&
      width >= levels[levels.length - 1].contentColumn
    ) {
      // List items are single lines, so a wrapped line joins the item.
      const wrapped = out[out.length - 1].ops;
      if (wrapped.length) wrapped.push({ insert: " " });
      wrapped.push(...parseInline(raw.trim()));
      continue;
    }

    const quote = QUOTE.exec(raw);
    if (quote) {
      levels.length = 0;
      add(parseInline(raw.slice(quote[0].length)), { blockquote: true });
      continue;
    }

    const heading = HEADING.exec(raw);
    if (heading) {
      levels.length = 0;
      add(parseInline(heading[2] ?? ""), {
        header: Math.min(heading[1].length, 3),
      });
      continue;
    }

    const underline = UNDERLINE.exec(raw);
    if (isAfterParagraph && underline) {
      out[out.length - 1].attributes.header = underline[1][0] === "=" ? 1 : 2;
      isAfterParagraph = false;
      continue;
    }

    if (item && !RULE.test(raw)) {
      const [, , marker, space, text] = item;
      const task = TASK.exec(text);
      const level = levelOf(levels, width, out[out.length - 1]);
      levels.length = level;
      levels.push({
        column: width,
        contentColumn:
          width +
          marker.length +
          (!space.length || space.length > 4 ? 1 : space.length),
      });
      add(parseInline(task ? task[2] : text), {
        list: task
          ? task[1] === " "
            ? "unchecked"
            : "checked"
          : marker.length > 1
            ? "ordered"
            : "bullet",
        ...(level ? { indent: level } : {}),
      });
      continue;
    }

    levels.length = 0;
    add(parseInline(raw.trimEnd()));
    isAfterParagraph = !RULE.test(raw);
  }

  const delta = new Delta();
  for (const { ops, attributes } of out) {
    for (const op of ops) delta.push(op as never);
    delta.insert("\n", attributes);
  }
  if (!delta.ops.length) delta.insert("\n");
  return { ops: delta.ops as QuillOp[] };
}

const ENTITIES: Record<string, string> = {
  amp: "&",
  lt: "<",
  gt: ">",
  quot: '"',
  apos: "'",
  nbsp: "\u00a0",
};
const PUNCTUATION = /[!-/:-@[-`{-~]/;
const MARK_OPEN = /<mark(\s[^>]*)?>/iy;
const MARK_COLOR = /\bdata-color\s*=\s*["']?([\w-]+)/i;
const AUTOLINK = /<((?:https?|mailto):[^>\s]+)>/y;
const BARE_URL = /https?:\/\/[^\s<]+/y;

function parseInline(text: string): QuillOp[] {
  const ops: QuillOp[] = [];
  scan(text, {}, ops);
  return ops;
}

function scan(text: string, marks: Attributes, ops: QuillOp[]) {
  let buffer = "";
  const push = (insert: string, attributes: Attributes) => {
    if (insert)
      ops.push(
        Object.keys(attributes).length ? { insert, attributes } : { insert },
      );
  };
  const flush = () => {
    push(buffer, marks);
    buffer = "";
  };
  const enter = (inner: string, more: Attributes) => {
    flush();
    scan(inner, { ...marks, ...more }, ops);
  };

  for (let i = 0; i < text.length; ) {
    const char = text[i];
    const next = text[i + 1] ?? "";

    if (char === "\\" && next && PUNCTUATION.test(next)) {
      buffer += next;
      i += 2;
      continue;
    }

    if (char === "`") {
      const end = endOfCode(text, i);
      buffer += text.slice(i, end);
      i = end;
      continue;
    }

    if (char === "<") {
      if (text.slice(i, i + 3).toLowerCase() === "<u>") {
        const close = indexOfClose(text, "</u>", i + 3);
        if (close !== -1) {
          enter(text.slice(i + 3, close), { underline: true });
          i = close + 4;
          continue;
        }
      }
      const mark = matchAt(MARK_OPEN, text, i);
      if (mark) {
        const start = i + mark[0].length;
        const close = indexOfClose(text, "</mark>", start);
        if (close !== -1) {
          const name = MARK_COLOR.exec(mark[1] ?? "")?.[1].toLowerCase();
          enter(text.slice(start, close), {
            highlight: isHighlight(name) ? name : "yellow",
          });
          i = close + "</mark>".length;
          continue;
        }
      }
      const autolink = matchAt(AUTOLINK, text, i);
      if (autolink) {
        flush();
        push(autolink[1], { ...marks, link: autolink[1] });
        i += autolink[0].length;
        continue;
      }
    }

    if (char === "!" && next === "[") {
      const image = matchLink(text, i + 1);
      if (image) {
        buffer += text.slice(i, image.end);
        i = image.end;
        continue;
      }
    }

    if (char === "[") {
      const link = matchLink(text, i);
      if (link?.target) {
        enter(link.label, { link: link.target });
        i = link.end;
        continue;
      }
    }

    if (char === "=" && next === "=") {
      const close = endOfHighlight(text, i + 2);
      if (close !== null) {
        enter(text.slice(i + 2, close), { highlight: "yellow" });
        i = close + 2;
        continue;
      }
    }

    if (char === "*" || char === "_" || char === "~") {
      const emphasis = matchEmphasis(text, i);
      if (emphasis) {
        enter(emphasis.inner, emphasis.marks);
        i += emphasis.length;
        continue;
      }
    }

    if (char === "h" && !marks.link) {
      const bare = matchAt(BARE_URL, text, i);
      if (bare) {
        let url = bare[0].replace(/[.,;:!?*_~=]+$/, "");
        if (url.endsWith(")") && !url.includes("(")) url = url.slice(0, -1);
        const address = url.replace(/\\([!-/:-@[-`{-~])/g, "$1");
        flush();
        push(address, { ...marks, link: address });
        i += url.length;
        continue;
      }
    }

    if (char === "&") {
      const entity = matchAt(ENTITY, text, i);
      if (entity) {
        buffer += decodeEntity(entity[1]);
        i += entity[0].length;
        continue;
      }
    }

    buffer += char;
    i++;
  }
  flush();
}

function decodeEntity(body: string): string {
  if (!body.startsWith("#")) return ENTITIES[body] ?? `&${body};`;
  const isHex = /^#x/i.test(body);
  const code = Number.parseInt(body.slice(isHex ? 2 : 1), isHex ? 16 : 10);
  return code > 0 && code <= 0x10ffff
    ? String.fromCodePoint(code)
    : `&${body};`;
}

/** Past the code span that starts here, or past its unmatched backticks. */
function endOfCode(text: string, start: number): number {
  const run = matchAt(BACKTICKS, text, start)?.[0] ?? "`";
  const close = text.indexOf(run, start + run.length);
  return (close === -1 ? start : close) + run.length;
}

function indexOfClose(text: string, close: string, from: number): number {
  const lower = text.toLowerCase();
  for (let i = from; i < text.length; i++) {
    if (text[i] === "\\") i++;
    else if (lower.startsWith(close, i)) return i;
  }
  return -1;
}

function matchLink(text: string, start: number) {
  const labelEnd = closing(text, start, "[", "]");
  if (labelEnd === null || text[labelEnd + 1] !== "(") return null;
  const targetEnd = closing(text, labelEnd + 1, "(", ")");
  if (targetEnd === null) return null;
  let target = text
    .slice(labelEnd + 2, targetEnd)
    .trim()
    .replace(/\s+["'(].*$/, "")
    .trim();
  if (target.length > 1 && target.startsWith("<") && target.endsWith(">"))
    target = target.slice(1, -1);
  return {
    label: text.slice(start + 1, labelEnd),
    target: target.replace(/\\(.)/g, "$1"),
    end: targetEnd + 1,
  };
}

function closing(
  text: string,
  start: number,
  open: string,
  close: string,
): number | null {
  let depth = 0;
  for (let i = start; i < text.length; i++) {
    if (text[i] === "\\") i++;
    else if (text[i] === open) depth++;
    else if (text[i] === close && --depth === 0) return i;
  }
  return null;
}

/** Where the closing "==" starts; it can't sit in a code span or a link. */
function endOfHighlight(text: string, first: number): number | null {
  if (!text[first]?.trim()) return null;
  for (let i = first; i < text.length; i++) {
    const char = text[i];
    if (char === "\\") i++;
    else if (char === "`") i = endOfCode(text, i) - 1;
    else if (char === "[") {
      const link = matchLink(text, i);
      if (link) i = link.end - 1;
    } else if (i > first && text.startsWith("==", i) && text[i - 1].trim())
      return i;
  }
  return null;
}

const STRIKE = /~~(?!\s)(.+?)(?<!\s)~~/y;

const emphasisRuns = (mark: string): [RegExp, Attributes][] => [
  [
    new RegExp(`${mark}{3}(?!\\s)(.+?)(?<!\\s)${mark}{3}`, "y"),
    { bold: true, italic: true },
  ],
  [new RegExp(`${mark}{2}(?!\\s)(.+?)(?<!\\s)${mark}{2}`, "y"), { bold: true }],
  [
    new RegExp(
      `${mark}(?!\\s)((?:${mark}{2}.*?${mark}{2}|\\\\.|[^${mark}])+?)(?<!\\s)${mark}`,
      "y",
    ),
    { italic: true },
  ],
];
const STAR_RUNS = emphasisRuns("\\*");
const LINE_RUNS = emphasisRuns("_");

function matchEmphasis(
  text: string,
  start: number,
): { inner: string; length: number; marks: Attributes } | null {
  const char = text[start];
  if (char === "~") {
    const match = matchAt(STRIKE, text, start);
    return (
      match && {
        inner: match[1],
        length: match[0].length,
        marks: { strike: true },
      }
    );
  }
  // Underscores inside words stay as typed.
  if (char === "_" && ALPHANUMERIC.test(text[start - 1] ?? "")) return null;
  for (const [pattern, marks] of char === "*" ? STAR_RUNS : LINE_RUNS) {
    const match = matchAt(pattern, text, start);
    if (!match) continue;
    let inner = match[1];
    let end = start + match[0].length;
    // In "**bold *and italic***" the extra mark closes the inner run.
    if (marks.bold && !marks.italic)
      while (text[end] === char) {
        inner += char;
        end++;
      }
    if (char === "_" && ALPHANUMERIC.test(text[end] ?? "")) continue;
    return { inner, length: end - start, marks };
  }
  return null;
}

// ============================================================================
// Stored notes
// ============================================================================

/** Whether Markdown can hold everything in this note. */
export const canBeMarkdown = (content: string | null | undefined): boolean =>
  parseStoredContent(content).ops.every((op) => typeof op.insert === "string");

export const contentToMarkdown = (content: string | null | undefined) =>
  deltaToMarkdown(parseStoredContent(content).ops);

export const markdownToContent = (markdown: string) =>
  stringifyDelta(markdownToDelta(markdown));
