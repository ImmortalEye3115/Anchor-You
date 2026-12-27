import { toast } from "@/components/ui/toast";
import { copyText } from "@/lib/clipboard";
import { downloadBlob } from "@/lib/download";
import { fetchAttachmentBlob, getNoteAttachments } from "./api";
import {
  type CopyFormat,
  fileNameOf,
  filesUnderText,
  type NoteCopy,
  noteToMarkdown,
  noteToText,
} from "./note-copy";
import type { NoteAttachment } from "./types";

/** Sends the note as it is on screen: to the clipboard, a file or a PDF. */
export async function sendCopy(
  format: CopyFormat,
  {
    id,
    files,
    ...text
  }: {
    id: string;
    title: string;
    content: string;
    /** Missing until the strip has them. */
    files: NoteAttachment[] | undefined;
  },
): Promise<void> {
  try {
    const note = { ...text, files: files ?? (await getNoteAttachments(id)) };
    if (format === "copy") {
      await copyText(noteToText(note));
      toast.success("Text copied");
    } else if (format === "text") {
      const name = `${fileNameOf(note.title)}.txt`;
      downloadBlob(textFile(`${noteToText(note)}\n`, "text/plain"), name);
    } else if (format === "markdown") await sendMarkdown(note);
    else await printNote(note);
  } catch {
    toast.error(
      format === "copy"
        ? "Couldn’t copy the text"
        : "Couldn’t make a copy of this note",
    );
  }
}

const textFile = (text: string, type: string) =>
  new Blob([text], { type: `${type};charset=utf-8` });

async function sendMarkdown(note: NoteCopy) {
  const { name, markdown, files } = noteToMarkdown(note);
  if (!files.length)
    return downloadBlob(textFile(markdown, "text/markdown"), `${name}.md`);
  const { strToU8, zipSync } = await import("fflate");
  const entries = await Promise.all(
    files.map(async ({ file, path }) => {
      const blob = await fetchAttachmentBlob(file.noteId, file.id);
      return [path, new Uint8Array(await blob.arrayBuffer())] as const;
    }),
  );
  // Pictures and audio are compressed already.
  const zip = zipSync(
    { [`${name}.md`]: strToU8(markdown), ...Object.fromEntries(entries) },
    { level: 0 },
  );
  downloadBlob(
    new Blob([zip as Uint8Array<ArrayBuffer>], { type: "application/zip" }),
    `${name}.zip`,
  );
}

async function printNote(note: NoteCopy) {
  const [{ noteToPrint, PRINT_CSS }, { printPage }] = await Promise.all([
    import("./print-note"),
    import("@/lib/print"),
  ]);
  const pictures = new Map<string, string>();
  await Promise.all(
    note.files.map(async (file) => {
      if (file.type !== "image") return;
      const blob = await fetchAttachmentBlob(file.noteId, file.id);
      pictures.set(file.id, URL.createObjectURL(blob));
    }),
  );
  await printPage(
    note.title.trim() || "Untitled",
    noteToPrint(note, filesUnderText(note), pictures),
    PRINT_CSS,
  );
  setTimeout(() => {
    for (const url of pictures.values()) URL.revokeObjectURL(url);
  }, 60_000);
}
