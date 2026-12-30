"use client";

import { Check, Lock } from "lucide-react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { CardTags } from "@/features/notes/components/card-tags";
import { ReminderChip } from "@/features/notes/components/reminder-chip";
import { hasTitle } from "@/features/notes/title";
import type { Note } from "@/features/notes/types";
import type { TagLabel } from "@/features/tags/types";
import { cn } from "@/lib/utils";
import { askToUnlock, checkIdleTime, useLocksStore } from "./store";

/**
 * A locked note's card. The words under the frost are made up, so nothing of
 * the note is in the page but a title that may show.
 */
export function LockedNoteCard({
  note,
  tagMap,
  picking,
  picked,
  onPick,
}: {
  note: Note;
  tagMap: Map<string, TagLabel>;
  picking?: boolean;
  picked?: boolean;
  onPick?: (noteId: string, range: boolean) => void;
}) {
  const router = useRouter();
  const href = `/notes/${note.id}`;
  const title = hasTitle(note.title) ? note.title : "Locked note";
  const label = title ? `Locked note: ${title}` : "Locked note";
  return (
    <article
      data-note={note.background ?? ""}
      data-flip={note.id}
      aria-label={label}
      className={cn("nc nc-locked", picked && "picked")}
    >
      <Link
        href={href}
        aria-label={label}
        className="nc-link absolute inset-0 z-2 rounded-[inherit] outline-none"
        onClick={async (e) => {
          e.preventDefault();
          if (picking || e.metaKey || e.ctrlKey || e.shiftKey) {
            window.getSelection()?.removeAllRanges();
            onPick?.(note.id, e.shiftKey);
            return;
          }
          checkIdleTime();
          const { unlocked } = useLocksStore.getState();
          if (unlocked.has(note.id) || (await askToUnlock(note.id)))
            router.push(href);
        }}
        onKeyDown={(e) => {
          if (e.key === " " && onPick) {
            e.preventDefault();
            onPick(note.id, e.shiftKey);
          }
        }}
      />
      {onPick && (
        <button
          type="button"
          className="nc-pick"
          aria-label={`Select ${title}`}
          aria-pressed={!!picked}
          onClick={(e) => {
            e.stopPropagation();
            onPick(note.id, e.shiftKey);
          }}
        >
          <Check aria-hidden />
        </button>
      )}
      <div className="nc-in">
        <div className="nc-lock-row">
          <Lock aria-hidden />
          <div className="nc-glow">
            <div className="nc-title" aria-hidden>
              {title}
            </div>
            <div className="nc-title">{title}</div>
          </div>
        </div>
        <div className="nc-main">
          <div className="nc-frost" aria-hidden>
            Aaaaaaa aaaa aaaaaaaa
          </div>
          <div className="nc-row">
            <div className="nc-frost" aria-hidden>
              Aaaaa aaaaaaa
            </div>
            <CardTags tagIds={note.tagIds} tagMap={tagMap} />
            <div className="nc-foot">
              {note.reminder && (
                <ReminderChip
                  noteId={note.id}
                  reminder={note.reminder}
                  size="sm"
                />
              )}
              {/* Keeps the height of a card that shows its date. */}
              <span className="nc-date invisible" aria-hidden>
                0
              </span>
            </div>
          </div>
        </div>
      </div>
    </article>
  );
}
