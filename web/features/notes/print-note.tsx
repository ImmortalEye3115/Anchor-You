import { flushSync } from "react-dom";
import { createRoot } from "react-dom/client";
import { NoteBody } from "./components/note-body";
import { deltaToBlocks, type NoteBlock } from "./note-blocks";
import type { NoteCopy } from "./note-copy";
import { mediaLabel, mediaOf, type NoteMedia } from "./note-media";
import { hasTitle } from "./title";
import type { NoteAttachment } from "./types";

export const PRINT_CSS = `
@page { margin: 18mm 16mm; }
html, body { height: auto !important; overflow: visible !important; background: #fff !important; }
body { margin: 0; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
.print-title { margin: 0 0 14px; font-size: 24px; font-weight: 700; line-height: 1.25; overflow-wrap: anywhere; }
.print-picture { display: block; margin: 10px 0; max-height: 235mm; border-radius: 8px; break-inside: avoid; }
.print-picture[data-size="small"] { max-width: 33%; }
.print-picture[data-size="medium"] { max-width: 66%; }
.print-picture[data-size="full"] { max-width: 100%; }
.doc li, .doc blockquote { break-inside: avoid; }
.doc .x-h1, .doc .x-h2, .doc .x-h3 { break-after: avoid; }
.doc pre { white-space: pre-wrap; overflow-wrap: anywhere; }
.doc p:empty { min-height: 1lh; }
`;

type Part = { media: NoteMedia; level: number } | { blocks: NoteBlock[] };

function partsOf(blocks: NoteBlock[]): Part[] {
  const parts: Part[] = [];
  for (const block of blocks) {
    const last = parts[parts.length - 1];
    if (block.media) parts.push({ media: block.media, level: block.level });
    else if (last && "blocks" in last) last.blocks.push(block);
    else parts.push({ blocks: [block] });
  }
  return parts;
}

/** The note as a page of HTML; `pictures` has the address of each picture. */
export function noteToPrint(
  { title, content }: NoteCopy,
  under: NoteAttachment[],
  pictures: Map<string, string>,
): string {
  const parts: Part[] = [
    ...partsOf(deltaToBlocks(content)),
    ...under.map((file) => ({ media: mediaOf(file), level: 0 })),
  ];
  const page = document.createElement("div");
  const root = createRoot(page);
  flushSync(() =>
    root.render(
      <>
        {hasTitle(title) && <h1 className="print-title">{title}</h1>}
        {parts.map((part, i) => {
          if ("blocks" in part)
            return <NoteBody key={i} blocks={part.blocks} keepsEmptyLines />;
          const { media, level } = part;
          const src = pictures.get(media.id);
          return src ? (
            <img
              key={i}
              className="print-picture"
              data-size={media.size}
              style={{ marginLeft: level * 24 }}
              src={src}
              alt=""
            />
          ) : (
            <p key={i}>{mediaLabel(media)}</p>
          );
        })}
      </>,
    ),
  );
  const html = page.innerHTML;
  root.unmount();
  return html;
}
