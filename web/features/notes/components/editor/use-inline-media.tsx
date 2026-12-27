"use client";

import { useQuery } from "@tanstack/react-query";
import {
  CircleAlert,
  Copy,
  ImageOff,
  Maximize2,
  Scissors,
  X,
} from "lucide-react";
import * as React from "react";
import { createPortal } from "react-dom";
import { toast } from "@/components/ui/toast";
import { cn } from "@/lib/utils";
import { getNoteAttachments } from "../../api";
import { useAttachmentBlob } from "../../hooks/use-attachment-blob";
import {
  isAudioName,
  MEDIA_SIZES,
  type MediaSize,
  mediaOfNode,
  type NoteMedia,
} from "../../note-media";
import type { QuillInstance } from "../../quill";
import type { NoteAttachment } from "../../types";
import { VoiceCard } from "../attachments/attachment-tiles";
import { startMediaDrag } from "./media-drag";
import { isMediaAt, moveMedia, resizeMedia } from "./media-edits";

const SIZE_NAMES: Record<MediaSize, [short: string, long: string]> = {
  small: ["S", "Small"],
  medium: ["M", "Medium"],
  full: ["L", "Full width"],
};

const keepFocus = (e: React.MouseEvent) => e.preventDefault();

let serial = 0;
const keys = new WeakMap<Element, string>();
const keyOf = (node: Element) => {
  let key = keys.get(node);
  if (!key) {
    key = `m${++serial}`;
    keys.set(node, key);
  }
  return key;
};

/** Draws the pictures and audio in the text's boxes. */
export function InlineMedia({
  containerEl,
  getQuill,
  noteId,
  readOnly,
  onOpen,
  markGap,
  clearGap,
}: {
  containerEl: HTMLElement | null;
  getQuill: () => QuillInstance | null;
  noteId?: string;
  readOnly: boolean;
  onOpen?: (id: string) => void;
  /** Marks where a file would land; null off the text. */
  markGap: (x: number, y: number) => number | null;
  clearGap: () => void;
}) {
  const [nodes, setNodes] = React.useState<HTMLElement[]>([]);
  const [selected, setSelected] = React.useState<HTMLElement | null>(null);
  const { data: attachments } = useQuery({
    queryKey: ["attachments", noteId],
    queryFn: () => getNoteAttachments(noteId as string),
    enabled: !!noteId && nodes.length > 0,
  });

  React.useEffect(() => {
    if (!containerEl) return;
    const collect = () => {
      const found = [
        ...containerEl.querySelectorAll<HTMLElement>(".ql-editor > .ql-media"),
      ];
      setNodes((shown) =>
        found.length === shown.length && found.every((n, i) => n === shown[i])
          ? shown
          : found,
      );
    };
    collect();
    const observer = new MutationObserver(collect);
    observer.observe(containerEl, { childList: true, subtree: true });
    return () => observer.disconnect();
  }, [containerEl]);

  // Follows Quill if it is rebuilt under the same box.
  // biome-ignore lint/correctness/useExhaustiveDependencies: nodes change with it
  React.useEffect(() => {
    const quill = getQuill();
    if (!quill || readOnly) return;
    const update = () => {
      const range = quill.getSelection();
      const isOne = range?.length === 1 && isMediaAt(quill, range.index);
      setSelected(
        isOne ? (quill.getLine(range.index)[0]?.domNode ?? null) : null,
      );
    };
    update();
    quill.on("editor-change", update);
    return () => quill.off("editor-change", update);
  }, [getQuill, readOnly, nodes]);

  React.useEffect(() => {
    for (const node of nodes)
      node.toggleAttribute("data-selected", node === selected);
  }, [nodes, selected]);

  const indexOf = (node: HTMLElement) => {
    const quill = getQuill();
    const line = quill?.scroll.find(node);
    return quill && line ? { quill, index: quill.getIndex(line) } : null;
  };

  const select = (node: HTMLElement) => {
    const place = indexOf(node);
    place?.quill.focus();
    place?.quill.setSelection(place.index, 1, "user");
  };

  return nodes.map((node) => {
    const media = mediaOfNode(node);
    if (!media) return null;
    const known = attachments?.find((a) => a.id === media.id);
    return createPortal(
      <MediaBox
        media={media}
        noteId={noteId}
        attachment={known}
        isGone={!!attachments && !known}
        readOnly={readOnly}
        onPress={(e) => {
          if (readOnly || (e.target as Element).closest(".im-bar, .a-bar"))
            return;
          startMediaDrag(e, node, {
            over: (x, y) => markGap(x, y) !== null,
            drop: (x, y) => {
              const place = indexOf(node);
              const to = markGap(x, y);
              if (place && to !== null) moveMedia(place.quill, place.index, to);
            },
            leave: clearGap,
          });
        }}
        onSelect={() => select(node)}
        onClip={(action) => {
          select(node);
          // Sends the event that Ctrl+C does; the newer clipboard API needs
          // https, which a server at home often lacks.
          if (!document.execCommand(action))
            toast.error(`Couldn’t ${action} ${media.name}`);
          else if (action === "copy") toast.success("Copied");
        }}
        onResize={(size) => {
          const place = indexOf(node);
          if (place) resizeMedia(place.quill, place.index, size);
        }}
        onRemove={() => {
          const place = indexOf(node);
          if (!place) return;
          place.quill.history.cutoff();
          place.quill.updateContents(
            {
              ops: [
                ...(place.index ? [{ retain: place.index }] : []),
                { delete: 1 },
              ],
            },
            "user",
          );
          place.quill.history.cutoff();
        }}
        onOpen={() => onOpen?.(media.id)}
      />,
      node,
      keyOf(node),
    );
  });
}

function MediaBox({
  media,
  noteId,
  attachment,
  isGone,
  readOnly,
  onPress,
  onClip,
  onSelect,
  onResize,
  onRemove,
  onOpen,
}: {
  media: NoteMedia;
  noteId?: string;
  attachment?: NoteAttachment;
  isGone: boolean;
  readOnly: boolean;
  onPress: (e: React.PointerEvent<HTMLElement>) => void;
  onClip: (action: "cut" | "copy") => void;
  onSelect: () => void;
  onResize: (size: MediaSize) => void;
  onRemove: () => void;
  onOpen: () => void;
}) {
  const isAudio = attachment
    ? attachment.type === "audio"
    : isAudioName(media.name);
  const removeButton = !readOnly && (
    <button
      type="button"
      aria-label={`Take ${media.name} out of the text`}
      title="Take out of the text"
      onMouseDown={keepFocus}
      onClick={onRemove}
    >
      <X aria-hidden />
    </button>
  );

  const openButton = (
    <button
      type="button"
      aria-label={`Open ${media.name}`}
      title="Open"
      onMouseDown={keepFocus}
      onClick={onOpen}
    >
      <Maximize2 aria-hidden />
    </button>
  );
  const clipboardButtons = (
    <>
      <button
        type="button"
        aria-label={`Cut ${media.name}`}
        title="Cut"
        onMouseDown={keepFocus}
        onClick={() => onClip("cut")}
      >
        <Scissors aria-hidden />
      </button>
      <button
        type="button"
        aria-label={`Copy ${media.name}`}
        title="Copy"
        onMouseDown={keepFocus}
        onClick={() => onClip("copy")}
      >
        <Copy aria-hidden />
      </button>
    </>
  );

  if (isGone || !noteId || (!attachment && isAudio))
    return (
      <div
        className="im-gone"
        data-loading={!isGone || undefined}
        onPointerDown={onPress}
      >
        <ImageOff aria-hidden />
        <span>
          {isGone ? `${media.name} isn’t in this note any more` : media.name}
        </span>
        {isGone && removeButton}
      </div>
    );
  if (isAudio && attachment)
    return (
      <div className="im-audio" onClick={readOnly ? undefined : onSelect}>
        <VoiceCard
          noteId={noteId}
          attachment={attachment}
          moving={false}
          onPointerDown={onPress}
          onKeyDown={() => {}}
        />
        <div className="im-bar" role="toolbar" aria-label={media.name}>
          {openButton}
          {!readOnly && clipboardButtons}
          {removeButton}
        </div>
      </div>
    );
  return (
    <div className="im-picture" data-size={media.size} onPointerDown={onPress}>
      <Picture
        noteId={noteId}
        media={media}
        onClick={readOnly ? onOpen : onSelect}
        onOpen={onOpen}
        label={`${media.name}, ${readOnly ? "open viewer" : "select"}`}
      />
      {!readOnly && (
        <div className="im-bar" role="toolbar" aria-label={media.name}>
          {MEDIA_SIZES.map((size) => {
            const [short, long] = SIZE_NAMES[size];
            return (
              <button
                key={size}
                type="button"
                aria-label={long}
                title={long}
                aria-pressed={size === media.size}
                onMouseDown={keepFocus}
                onClick={() => size !== media.size && onResize(size)}
              >
                {short}
              </button>
            );
          })}
          {openButton}
          {clipboardButtons}
          {removeButton}
        </div>
      )}
    </div>
  );
}

function Picture({
  noteId,
  media,
  label,
  onClick,
  onOpen,
}: {
  noteId: string;
  media: NoteMedia;
  label: string;
  onClick: () => void;
  onOpen: () => void;
}) {
  const { blobUrl, error, retry } = useAttachmentBlob(noteId, media.id);
  if (error)
    return (
      <div className="im-gone">
        <CircleAlert aria-hidden />
        <span>Couldn’t load {media.name}</span>
        <button type="button" className="im-retry" onClick={retry}>
          Try again
        </button>
      </div>
    );
  return (
    <button
      type="button"
      tabIndex={-1}
      className={cn("im-img", !blobUrl && "is-loading")}
      aria-label={label}
      onMouseDown={keepFocus}
      onClick={onClick}
      onDoubleClick={onOpen}
    >
      {blobUrl && <img src={blobUrl} alt={media.name} draggable={false} />}
    </button>
  );
}
