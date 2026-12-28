"use client";

import {
  Bell,
  BellRing,
  ImagePlus,
  List,
  ListChecks,
  Paperclip,
  Plus,
  Repeat,
} from "lucide-react";
import type { RefObject } from "react";
import * as React from "react";
import { createPortal } from "react-dom";
import { Avatar } from "@/components/ui/avatar";
import { LoadFailedRow } from "@/components/ui/empty-state";
import {
  Popover,
  PopoverContent,
  PopoverTrigger,
} from "@/components/ui/popover";
import { toast } from "@/components/ui/toast";
import { Tip } from "@/components/ui/tooltip";
import { sortTagsByName, type Tag, TagChip, TagPicker } from "@/features/tags";
import { useRovingFocus } from "@/lib/hooks/use-roving-focus";
import { useFlip } from "@/lib/use-flip";
import { cn } from "@/lib/utils";
import { fetchAttachmentBlob } from "../../api";
import {
  mapMediaInContent,
  mediaIdsIn,
  mediaInClipboard,
  mediaOf,
  type NoteMedia,
} from "../../note-media";
import { deltaToFullPlainText, isContentBlank } from "../../quill";
import { isReminderPast, reminderLabel } from "../../reminder";
import type { NoteAttachment, NoteReminder, ReminderChoice } from "../../types";
import {
  AttachmentStrip,
  type AttachmentStripHandle,
  type TextDrop,
} from "../attachments";
import {
  MarkdownEditor,
  type MediaTarget,
  RichTextEditor,
  type RichTextEditorHandle,
  type TextPlace,
} from "../editor";
import { formatCardDate } from "../note-card";
import { useRingOnce } from "../reminder-chip";
import { ReminderPopoverContent } from "../reminder-picker";
import { NoteOutline } from "./note-outline";
import { useTitleLine, withoutLineBreaks } from "./use-title-line";

export interface Person {
  id: string;
  name: string;
  profileImage?: string | null;
}

interface NoteEditorContentProps {
  noteId?: string;
  isNew: boolean;
  readOnly: boolean;
  tagsLocked: boolean;
  canSetReminder: boolean;
  canResetChecklist: boolean;
  readOnlyBar?: React.ReactNode;
  title: string;
  content: string;
  isMarkdown: boolean;
  updatedAt?: string;
  sharedBy?: Person | null;
  sharedWith: Person[];
  tagIds: string[];
  allTags: Tag[];
  tagsLoading: boolean;
  tagsLoadFailed: boolean;
  tagsRetrying: boolean;
  onRetryTags: () => void;
  reminder: NoteReminder | null;
  canUpload: boolean;
  isOwner: boolean;
  currentUserId: string | null;
  titleInputRef: RefObject<HTMLTextAreaElement | null>;
  contentEditorRef: RefObject<RichTextEditorHandle | null>;
  onEnsureNoteIdForAttachmentUpload?: () => Promise<string | null>;
  onTitleChange: (title: string) => void;
  onContentChange: (content: string) => void;
  onTagsChange: (tagIds: string[]) => void;
  onCreateTag: (name: string) => Promise<Tag | undefined>;
  onReminder: (reminder: ReminderChoice | null) => void;
  onReadOnlyAttempt?: () => void;
}

/** “Sam”, “Sam and Maya”, “Sam, Maya and 2 others”. */
function sharedLine(people: Person[]) {
  const firstNames = people.map((person) => person.name.split(" ")[0]);
  if (firstNames.length <= 2) return firstNames.join(" and ");
  if (firstNames.length === 3)
    return `${firstNames[0]}, ${firstNames[1]} and ${firstNames[2]}`;
  return `${firstNames[0]}, ${firstNames[1]} and ${firstNames.length - 2} others`;
}

export function NoteEditorContent(props: NoteEditorContentProps) {
  const root = React.useRef<HTMLDivElement>(null);
  const strip = React.useRef<AttachmentStripHandle>(null);
  const editorRef = props.contentEditorRef;
  const markdownRef = React.useRef<MediaTarget>(null);
  /** The text on screen, formatted or as Markdown. */
  const textNow = () => editorRef.current ?? markdownRef.current;
  /** Adds files to the strip and, once they are there, to the text. */
  const insertAt = (
    place: TextPlace | null | undefined,
    added: NoteAttachment[],
  ) => {
    if (!place) return;
    const text = textNow();
    if (added.length && text) text.insertMedia(place, added.map(mediaOf));
    else place.release();
  };
  const pickIntoText = () => {
    const place = textNow()?.caretPlace();
    strip.current?.pick((added) => insertAt(place, added));
  };
  const addIntoText = async (files: File[], place?: TextPlace | null) =>
    insertAt(place, (await strip.current?.add(files)) ?? []);
  /** A file from another note is added to this one first. */
  const pasteMedia = async (pasted: NoteMedia[]) => {
    const place = textNow()?.caretPlace();
    if (!place) return;
    const ready: NoteMedia[] = [];
    for (const media of pasted) {
      if (media.noteId === props.noteId) {
        ready.push(media);
        continue;
      }
      if (!props.canUpload) continue;
      try {
        const blob = await fetchAttachmentBlob(media.noteId, media.id);
        const file = new File([blob], media.name, { type: blob.type });
        const [added] = (await strip.current?.add([file])) ?? [];
        if (added) ready.push({ ...mediaOf(added), size: media.size });
      } catch {
        toast.error(`Couldn’t copy ${media.name} from the other note`);
      }
    }
    const text = textNow();
    if (ready.length && text) text.insertMedia(place, ready);
    else place.release();
  };
  const textDrop: TextDrop = {
    over: (x, y) => {
      const place = textNow()?.dropPlaceAt(x, y);
      place?.release();
      return !!place;
    },
    drop: (attachment, x, y) =>
      insertAt(textNow()?.dropPlaceAt(x, y), [attachment]),
    leave: () => textNow()?.hideDropLine(),
  };
  const dropping = useFileDrop(root, props.canUpload, {
    onOver: textDrop.over,
    onLeave: textDrop.leave,
    onDrop: (files, x, y) => {
      const place = textNow()?.dropPlaceAt(x, y);
      textDrop.leave();
      void addIntoText(files, place);
    },
  });
  const usedInText = React.useMemo(
    () => mediaIdsIn(props.content),
    [props.content],
  );
  const latestContent = React.useRef(props.content);
  latestContent.current = props.content;
  const removeFromText = (attachmentId: string) => {
    if (!usedInText.has(attachmentId)) return null;
    if (editorRef.current) {
      const edit = editorRef.current.removeMedia(attachmentId);
      return edit && (() => void edit.undo());
    }
    const before = props.content;
    const after = mapMediaInContent(before, (media) =>
      media.id === attachmentId ? null : media,
    );
    props.onContentChange(after);
    return () => {
      if (latestContent.current === after) props.onContentChange(before);
    };
  };
  const words = React.useMemo(
    () =>
      deltaToFullPlainText(props.content).trim().split(/\s+/).filter(Boolean)
        .length,
    [props.content],
  );
  const edited = props.updatedAt ? formatCardDate(props.updatedAt) : null;
  const people = props.sharedBy ? [] : props.sharedWith;
  const [fileCount, setFileCount] = React.useState(0);
  const [isPanelOpen, setIsPanelOpen] = React.useState(false);
  const startersRoving = useRovingFocus<HTMLDivElement>();
  const titleLine = useTitleLine(
    props.titleInputRef,
    props.contentEditorRef,
    props.onTitleChange,
  );

  const starters = !props.readOnly &&
    !props.isMarkdown &&
    !fileCount &&
    isContentBlank(props.content) && (
      <div
        ref={startersRoving.ref}
        className="em-start"
        role="toolbar"
        aria-label="Start with"
        onFocus={startersRoving.onFocus}
        onKeyDown={startersRoving.onKeyDown}
      >
        <button
          type="button"
          onClick={() =>
            props.contentEditorRef?.current?.startList?.("unchecked")
          }
        >
          <ListChecks aria-hidden />
          Checklist
        </button>
        <button
          type="button"
          onClick={() => props.contentEditorRef?.current?.startList?.("bullet")}
        >
          <List aria-hidden />
          List
        </button>
        {props.canUpload && (
          <button type="button" onClick={() => strip.current?.pick()}>
            <ImagePlus aria-hidden />
            Picture or audio
          </button>
        )}
        <span className="hint">
          or type <kbd>/</kbd> for more
        </span>
      </div>
    );

  return (
    <div ref={root} className="note-in">
      {props.readOnlyBar}
      {props.readOnly ? (
        <h1 className="n-title">{props.title || "Untitled"}</h1>
      ) : (
        <TitleField
          ref={props.titleInputRef}
          value={props.title}
          onChange={(title) => props.onTitleChange(withoutLineBreaks(title))}
          onKeyDown={titleLine.onKeyDown}
          onPaste={titleLine.onPaste}
        />
      )}
      {!props.isNew && (edited || props.sharedBy || people.length > 0) && (
        <div className="meta">
          {edited && (
            <span>
              Edited{" "}
              {edited === "Today" || edited === "Yesterday"
                ? edited.toLowerCase()
                : edited}
            </span>
          )}
          {edited && <span aria-hidden>·</span>}
          <span>
            {words} {words === 1 ? "word" : "words"}
          </span>
          {props.sharedBy && (
            <>
              <span aria-hidden>·</span>
              <span className="who">
                <Avatar
                  id={props.sharedBy.id}
                  name={props.sharedBy.name}
                  src={props.sharedBy.profileImage}
                  size="xs"
                />
                Shared by {props.sharedBy.name.split(" ")[0]}
              </span>
            </>
          )}
          {people.length > 0 && (
            <>
              <span aria-hidden>·</span>
              <span className="who">
                <span className="flex -space-x-1.5">
                  {people.slice(0, 3).map((person) => (
                    <Avatar
                      key={person.id}
                      id={person.id}
                      name={person.name}
                      src={person.profileImage}
                      size="xs"
                      ring
                    />
                  ))}
                </span>
                Shared with {sharedLine(people)}
              </span>
            </>
          )}
        </div>
      )}
      <TagRow {...props} />
      <AttachmentStrip
        ref={strip}
        noteId={props.noteId}
        canEdit={props.canUpload}
        isOwner={props.isOwner}
        currentUserId={props.currentUserId}
        onEnsureNoteId={props.onEnsureNoteIdForAttachmentUpload}
        dropping={!!dropping}
        onFileCount={setFileCount}
        isPanelOpen={isPanelOpen}
        onPanelToggle={setIsPanelOpen}
        isPanelInToolbar={!props.isMarkdown && !props.readOnly}
        textDrop={textDrop}
        usedInText={usedInText}
        onRemoveFromText={removeFromText}
      />
      <div
        className={cn("ed-body", props.readOnly && "mt-4.5")}
        onKeyDownCapture={(e) => {
          const typing =
            (e.key.length === 1 ||
              e.key === "Enter" ||
              e.key === "Backspace") &&
            !e.metaKey &&
            !e.ctrlKey &&
            !e.altKey;
          const pasting =
            (e.metaKey || e.ctrlKey) &&
            !e.altKey &&
            e.key.toLowerCase() === "v";
          if (
            props.readOnly &&
            (typing || pasting) &&
            (e.target as HTMLElement).closest(".ql-editor") &&
            !(e.key === "Enter" && (e.target as HTMLElement).closest("a"))
          ) {
            e.preventDefault();
            props.onReadOnlyAttempt?.();
          }
        }}
        onPasteCapture={(e) => {
          const files = [...e.clipboardData.files];
          // Office apps add a picture of the text they copy.
          if (
            files.length &&
            props.canUpload &&
            !e.clipboardData.getData("text/plain").trim()
          ) {
            e.preventDefault();
            e.stopPropagation();
            void addIntoText(files, textNow()?.caretPlace());
            return;
          }
          const isInText = !!(e.target as HTMLElement).closest(
            ".ql-editor, .md-field",
          );
          if (props.readOnly && isInText) {
            e.preventDefault();
            props.onReadOnlyAttempt?.();
            return;
          }
          const media = isInText && mediaInClipboard(e.clipboardData);
          if (media) {
            e.preventDefault();
            e.stopPropagation();
            void pasteMedia(media);
          }
        }}
        onClickCapture={(e) => {
          if (props.readOnly && (e.target as HTMLElement).closest(".ql-ui"))
            props.onReadOnlyAttempt?.();
        }}
      >
        {props.isMarkdown ? (
          <MarkdownEditor
            ref={markdownRef}
            value={props.content}
            onChange={props.onContentChange}
            readOnly={props.readOnly}
          />
        ) : (
          <RichTextEditor
            ref={props.contentEditorRef}
            value={props.content}
            onChange={props.onContentChange}
            placeholder={props.isNew ? "Start writing" : "Write something"}
            readOnly={props.readOnly}
            onAddAttachment={props.canUpload ? pickIntoText : undefined}
            onOpenMedia={(id) => strip.current?.open(id)}
            mediaToggle={{
              count: fileCount,
              isOpen: isPanelOpen,
              onToggle: () => setIsPanelOpen((was) => !was),
            }}
            below={starters}
            noteId={props.noteId}
            firstLine={titleLine.firstLine}
          />
        )}
      </div>
      <NoteOutline root={root} />
      {dropping &&
        createPortal(
          <div className="drop-ov" aria-hidden>
            <span className="drop-label">
              <Paperclip />
              Drop to attach
            </span>
          </div>,
          dropping,
        )}
    </div>
  );
}

const supportsFieldSizing =
  typeof CSS !== "undefined" && CSS.supports("field-sizing", "content");

function TitleField({
  ref,
  value,
  onChange,
  onKeyDown,
  onPaste,
}: {
  ref: RefObject<HTMLTextAreaElement | null>;
  value: string;
  onChange: (value: string) => void;
  onKeyDown: React.KeyboardEventHandler<HTMLTextAreaElement>;
  onPaste: React.ClipboardEventHandler<HTMLTextAreaElement>;
}) {
  // biome-ignore lint/correctness/useExhaustiveDependencies: the height follows the text.
  React.useLayoutEffect(() => {
    const field = ref.current;
    if (!field || supportsFieldSizing) return;
    const fitHeight = () => {
      field.style.height = "auto";
      field.style.height = `${field.scrollHeight}px`;
    };
    fitHeight();
    const observer = new ResizeObserver(fitHeight);
    observer.observe(field);
    return () => observer.disconnect();
  }, [ref, value]);

  return (
    <textarea
      ref={ref}
      className="n-title"
      rows={1}
      value={value}
      aria-label="Title"
      placeholder="Title"
      spellCheck={false}
      onChange={(e) => onChange(e.target.value)}
      onKeyDown={onKeyDown}
      onPaste={onPaste}
    />
  );
}

/** Returns the note while files are over it. */
function useFileDrop(
  root: React.RefObject<HTMLElement | null>,
  enabled: boolean,
  handlers: {
    onOver: (x: number, y: number) => void;
    onLeave: () => void;
    onDrop: (files: File[], x: number, y: number) => void;
  },
) {
  const [overNote, setOverNote] = React.useState<HTMLElement | null>(null);
  const handlersRef = React.useRef(handlers);
  handlersRef.current = handlers;

  React.useEffect(() => {
    const note = root.current?.closest<HTMLElement>(".note");
    if (!note || !enabled) return;
    let depth = 0;
    const carriesFiles = (e: DragEvent) =>
      !!e.dataTransfer?.types.includes("Files");
    const enter = (e: DragEvent) => {
      if (!carriesFiles(e)) return;
      depth++;
      setOverNote(note);
    };
    const leave = (e: DragEvent) => {
      if (!carriesFiles(e)) return;
      if (--depth <= 0) {
        depth = 0;
        setOverNote(null);
        handlersRef.current.onLeave();
      }
    };
    const dragover = (e: DragEvent) => {
      if (!carriesFiles(e)) return;
      e.preventDefault();
      if (e.dataTransfer) e.dataTransfer.dropEffect = "copy";
      handlersRef.current.onOver(e.clientX, e.clientY);
    };
    // Caught before Quill sees it, or the file lands in the text.
    const drop = (e: DragEvent) => {
      if (!carriesFiles(e)) return;
      e.preventDefault();
      e.stopPropagation();
      depth = 0;
      setOverNote(null);
      handlersRef.current.onDrop(
        [...(e.dataTransfer?.files ?? [])],
        e.clientX,
        e.clientY,
      );
    };
    note.addEventListener("dragenter", enter, true);
    note.addEventListener("dragleave", leave, true);
    note.addEventListener("dragover", dragover, true);
    note.addEventListener("drop", drop, true);
    return () => {
      note.removeEventListener("dragenter", enter, true);
      note.removeEventListener("dragleave", leave, true);
      note.removeEventListener("dragover", dragover, true);
      note.removeEventListener("drop", drop, true);
      setOverNote(null);
    };
  }, [root, enabled]);

  return overNote;
}

function TagRow(props: NoteEditorContentProps) {
  const roving = useRovingFocus<HTMLDivElement>();
  const row = roving.ref;
  const flip = useFlip(row, { pop: true });
  const [reminderOpen, setReminderOpen] = React.useState(false);
  const tags = sortTagsByName(
    props.tagIds.flatMap((id) => props.allTags.find((t) => t.id === id) ?? []),
  );
  const late = !!props.reminder && isReminderPast(props.reminder);
  const ringBell = useRingOnce(
    props.noteId ?? "new",
    late && props.canSetReminder,
  );
  const tagsFailed = props.tagsLoadFailed && props.tagIds.length > 0;
  if (props.tagsLocked && !tags.length && !tagsFailed) return null;

  const toggle = (tag: Tag) => {
    flip.prepare();
    props.onTagsChange(
      props.tagIds.includes(tag.id)
        ? props.tagIds.filter((x) => x !== tag.id)
        : [...props.tagIds, tag.id],
    );
  };

  const removeTag = (tag: Tag) => {
    const removeButton = row.current?.querySelector<HTMLElement>(
      `[data-flip="${CSS.escape(tag.id)}"] button`,
    );
    if (removeButton && row.current) {
      const buttons = [...row.current.querySelectorAll<HTMLElement>("button")];
      buttons[buttons.indexOf(removeButton) + 1]?.focus();
    }
    toggle(tag);
  };

  return (
    <div
      ref={row}
      className="n-tags"
      role="toolbar"
      aria-label="Tags"
      onFocus={roving.onFocus}
      onKeyDown={roving.onKeyDown}
    >
      {tagsFailed && (
        <LoadFailedRow
          message="Couldn’t load tags."
          onRetry={props.onRetryTags}
          isRetrying={props.tagsRetrying}
          className="w-full"
        />
      )}
      {tags.map((tag) => (
        <span
          key={tag.id}
          data-flip={tag.id}
          className="inline-flex min-w-0 max-w-full"
        >
          <TagChip
            name={tag.name}
            color={tag.color}
            emoji={tag.emoji}
            onRemove={props.tagsLocked ? undefined : () => removeTag(tag)}
            removeLabel={`Remove tag ${tag.name}`}
          />
        </span>
      ))}
      {props.reminder && props.canSetReminder && (
        <Popover open={reminderOpen} onOpenChange={setReminderOpen}>
          <Tip label="Change the reminder">
            <PopoverTrigger asChild>
              <button
                type="button"
                data-flip="rem"
                className={cn(
                  "inline-flex h-chip cursor-pointer items-center gap-1.25 whitespace-nowrap rounded-pill border-0 pr-2 pl-2.25 font-medium text-chip max-md:h-7.5 [&_svg]:size-3",
                  late
                    ? "bg-[color-mix(in_srgb,var(--late)_var(--mix-late),var(--note-surface))] text-late"
                    : "bg-note-surface text-foreground shadow-[inset_0_0_0_1px_color-mix(in_srgb,var(--note-border)_55%,transparent)] hover:shadow-[inset_0_0_0_1px_color-mix(in_srgb,var(--note-muted)_45%,transparent)] [&_svg]:text-note-muted",
                  ringBell &&
                    "[&_svg]:origin-[50%_15%] [&_svg]:animate-bell-ring",
                )}
              >
                {late ? (
                  <BellRing aria-hidden />
                ) : props.reminder.recurrence !== "none" ? (
                  <Repeat aria-hidden />
                ) : (
                  <Bell aria-hidden />
                )}
                {late && <span className="sr-only">Late: </span>}
                {reminderLabel(props.reminder)}
              </button>
            </PopoverTrigger>
          </Tip>
          <ReminderPopoverContent
            align="start"
            reminder={props.reminder}
            canResetChecklist={props.canResetChecklist}
            onReminder={props.onReminder}
            onClose={() => setReminderOpen(false)}
          />
        </Popover>
      )}
      {!props.tagsLocked && (
        <Popover>
          <PopoverTrigger asChild>
            <button
              type="button"
              data-flip="add"
              className="inline-flex h-chip cursor-pointer items-center gap-1.5 rounded-pill border-0 bg-transparent px-2.5 text-small text-note-muted hover:bg-note-surface hover:text-foreground max-md:h-7.5 [&_svg]:size-3.5"
            >
              <Plus aria-hidden />
              Add tag
            </button>
          </PopoverTrigger>
          <PopoverContent align="start" className="p-0">
            <TagPicker
              tags={props.allTags}
              loading={props.tagsLoading}
              loadFailed={props.tagsLoadFailed}
              isRetrying={props.tagsRetrying}
              onRetry={props.onRetryTags}
              state={(id) => props.tagIds.includes(id)}
              onToggle={toggle}
              onCreate={async (name) => {
                const created = await props.onCreateTag(name);
                if (created) {
                  flip.prepare();
                  props.onTagsChange([...props.tagIds, created.id]);
                }
                return created;
              }}
            />
          </PopoverContent>
        </Popover>
      )}
    </div>
  );
}
