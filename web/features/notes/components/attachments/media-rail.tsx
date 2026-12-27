"use client";

import { Mic } from "lucide-react";
import * as React from "react";
import { createPortal } from "react-dom";
import { cn } from "@/lib/utils";
import { useAttachmentBlob } from "../../hooks/use-attachment-blob";
import type { NoteAttachment } from "../../types";
import { scrollerOf } from "../editor/use-checklist-drag";

interface MediaRailProps {
  noteId: string;
  /** The strip; the rail shows once this has scrolled off the top. */
  strip: HTMLElement;
  files: NoteAttachment[];
  movingId?: string;
  onPointerDown: (
    e: React.PointerEvent<HTMLElement>,
    file: NoteAttachment,
  ) => void;
  onOpen: (file: NoteAttachment) => void;
}

/**
 * The note's files beside the text, to drag in without going back up to the
 * strip. Only for a mouse: the strip and the toolbar serve everyone else.
 */
export function MediaRail({
  noteId,
  strip,
  files,
  movingId,
  onPointerDown,
  onOpen,
}: MediaRailProps) {
  const [isShown, setIsShown] = React.useState(false);

  React.useEffect(() => {
    const observer = new IntersectionObserver(
      ([entry]) => {
        const { height, bottom } = entry.boundingClientRect;
        // No height: the whole note is hidden, as behind its history.
        setIsShown(
          !entry.isIntersecting &&
            height > 0 &&
            bottom <= (entry.rootBounds?.top ?? 0),
        );
      },
      { root: strip.closest(".ed-scroll") ?? scrollerOf(strip) },
    );
    observer.observe(strip);
    return () => observer.disconnect();
  }, [strip]);

  const note = strip.closest(".note");
  if (!note) return null;
  return createPortal(
    <div
      className="media-rail"
      data-shown={isShown || undefined}
      inert={!isShown}
      aria-hidden
    >
      {files.map((file) => (
        <RailFile
          key={file.id}
          noteId={noteId}
          file={file}
          isMoving={movingId === file.id}
          onPointerDown={(e) => onPointerDown(e, file)}
          onOpen={() => onOpen(file)}
        />
      ))}
    </div>,
    note,
  );
}

function RailFile({
  noteId,
  file,
  isMoving,
  onPointerDown,
  onOpen,
}: {
  noteId: string;
  file: NoteAttachment;
  isMoving: boolean;
  onPointerDown: (e: React.PointerEvent<HTMLElement>) => void;
  onOpen: () => void;
}) {
  const { blobUrl } = useAttachmentBlob(noteId, file.id);
  const isPicture = file.type === "image";
  return (
    <button
      type="button"
      tabIndex={-1}
      className={cn("mr-file", !isPicture && "mr-audio")}
      title={file.originalFilename}
      data-moving={isMoving || undefined}
      onPointerDown={onPointerDown}
      onClick={onOpen}
    >
      {isPicture ? (
        blobUrl && <img src={blobUrl} alt="" draggable={false} />
      ) : (
        <>
          <Mic />
          <span>{file.originalFilename}</span>
        </>
      )}
    </button>
  );
}
