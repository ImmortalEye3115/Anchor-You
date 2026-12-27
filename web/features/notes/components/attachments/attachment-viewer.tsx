"use client";

import * as DialogPrimitive from "@radix-ui/react-dialog";
import {
  ChevronLeft,
  ChevronRight,
  CircleAlert,
  Download,
  Trash2,
  X,
} from "lucide-react";
import * as React from "react";
import { toastHostRef } from "@/components/ui/toast";
import { downloadUrl } from "@/lib/download";
import { useAttachmentBlob } from "../../hooks/use-attachment-blob";
import type { NoteAttachment } from "../../types";
import { AudioStage, type AudioStageHandle, SKIP_SECONDS } from "./audio-stage";

export function Viewer({
  noteId,
  files,
  id,
  onShow,
  canDelete,
  onDelete,
  onReturnFocus,
}: {
  noteId: string;
  files: NoteAttachment[];
  id: string | null;
  onShow: (id: string | null) => void;
  canDelete: (a: NoteAttachment) => boolean;
  onDelete: (a: NoteAttachment) => void;
  /** True when it put focus back in the strip. */
  onReturnFocus: (fileId: string) => boolean;
}) {
  // The last file stays while the viewer fades out.
  const [last, setLast] = React.useState(id);
  if (id && id !== last) setLast(id);
  const file = files.find((x) => x.id === (id ?? last));
  const index = file ? files.indexOf(file) : -1;
  const isAudio = file?.type === "audio";
  const player = React.useRef<AudioStageHandle>(null);
  const { blob, blobUrl, error, retry } = useAttachmentBlob(
    noteId,
    file?.id ?? "",
  );
  const swipe = React.useRef<{ x: number; y: number } | null>(null);

  const go = (step: number) => {
    if (files.length < 2) return;
    const next = files[(index + step + files.length) % files.length];
    onShow(next.id);
  };

  const download = () => {
    if (blobUrl && file) downloadUrl(blobUrl, file.originalFilename);
  };

  return (
    <DialogPrimitive.Root
      open={!!id && !!file}
      onOpenChange={(open) => !open && onShow(null)}
    >
      <DialogPrimitive.Portal>
        {file && (
          <DialogPrimitive.Content
            ref={toastHostRef}
            className="viewer"
            aria-describedby={undefined}
            onCloseAutoFocus={(e) => {
              if (onReturnFocus(file.id)) e.preventDefault();
            }}
            onClick={(e) => {
              const isOnSomething = (e.target as Element).closest(
                "button, img, .vw-name, .vw-fail, .vw-wait, .vw-audio",
              );
              if (!isOnSomething) onShow(null);
            }}
            onKeyDown={(e) => {
              const isOnButton = (e.target as Element).closest(
                "button:not(.vw-nav)",
              );
              if (e.key === "ArrowLeft") go(-1);
              else if (e.key === "ArrowRight") go(1);
              else if (!isAudio) return;
              else if (e.key === "ArrowUp") player.current?.skip(SKIP_SECONDS);
              else if (e.key === "ArrowDown")
                player.current?.skip(-SKIP_SECONDS);
              else if (e.key === " " && !isOnButton) player.current?.toggle();
              else return;
              e.preventDefault();
            }}
          >
            <div className="vw-top">
              <div>
                <DialogPrimitive.Title className="vw-name">
                  {file.originalFilename}
                </DialogPrimitive.Title>
                <div className="vw-count">
                  {index + 1} of {files.length}
                </div>
              </div>
              <div className="vw-actions">
                <button
                  type="button"
                  aria-label="Download"
                  onClick={download}
                  disabled={!blobUrl}
                >
                  <Download aria-hidden />
                  <span className="vw-lbl">Download</span>
                </button>
                {canDelete(file) && (
                  <button
                    type="button"
                    aria-label="Delete"
                    onClick={() => onDelete(file)}
                  >
                    <Trash2 aria-hidden />
                    <span className="vw-lbl">Delete</span>
                  </button>
                )}
                <DialogPrimitive.Close className="vw-x" aria-label="Close">
                  <X aria-hidden />
                </DialogPrimitive.Close>
              </div>
            </div>
            <div
              className="vw-stage"
              onPointerDown={(e) => {
                if (e.pointerType !== "mouse")
                  swipe.current = { x: e.clientX, y: e.clientY };
              }}
              onPointerUp={(e) => {
                const start = swipe.current;
                swipe.current = null;
                if (!start) return;
                const dx = e.clientX - start.x;
                if (
                  Math.abs(dx) > 50 &&
                  Math.abs(dx) > Math.abs(e.clientY - start.y)
                )
                  go(dx < 0 ? 1 : -1);
              }}
            >
              <button
                type="button"
                className="vw-nav"
                aria-label="Previous"
                disabled={files.length < 2}
                onClick={() => go(-1)}
              >
                <ChevronLeft aria-hidden />
              </button>
              <div className="vw-img">
                {error ? (
                  <div className="vw-fail">
                    <CircleAlert aria-hidden />
                    {isAudio
                      ? "Couldn’t load the recording"
                      : "Couldn’t load the picture"}
                    <button type="button" onClick={retry}>
                      Try again
                    </button>
                  </div>
                ) : blob && blobUrl && isAudio ? (
                  <AudioStage
                    key={file.id}
                    ref={player}
                    name={file.originalFilename}
                    blob={blob}
                    blobUrl={blobUrl}
                  />
                ) : blobUrl ? (
                  <img
                    key={file.id}
                    src={blobUrl}
                    alt={file.originalFilename}
                  />
                ) : (
                  <div className="vw-wait" />
                )}
              </div>
              <button
                type="button"
                className="vw-nav"
                aria-label="Next"
                disabled={files.length < 2}
                onClick={() => go(1)}
              >
                <ChevronRight aria-hidden />
              </button>
            </div>
          </DialogPrimitive.Content>
        )}
      </DialogPrimitive.Portal>
    </DialogPrimitive.Root>
  );
}
