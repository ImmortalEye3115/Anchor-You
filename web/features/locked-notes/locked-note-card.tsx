"use client";

import { Check, Lock } from "lucide-react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { ReminderChip } from "@/features/notes/components/reminder-chip";
import { hasTitle } from "@/features/notes/title";
import type { Note } from "@/features/notes/types";
import { cn } from "@/lib/utils";
import { askToUnlock, checkIdleTime, useLocksStore } from "./store";

/**
 * A locked note's card. The words under the frost are made up, so nothing of
 * the note is in the page but a title that may show.
 */
export function LockedNoteCard({
  note,
  showsTitle,
  showsReminder,
  picking,
  picked,
  onPick,
}: {
  note: Note;
  showsTitle: boolean;
  showsReminder?: boolean;
  picking?: boolean;
  picked?: boolean;
  onPick?: (noteId: string, range: boolean) => void;
}) {
  const router = useRouter();
  const href = `/notes/${note.id}`;
  const title = showsTitle && hasTitle(note.title) ? note.title : "";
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
          aria-label={`Select ${title || "locked note"}`}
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
        {title && <div className="nc-title">{title}</div>}
        <div className="nc-frost" aria-hidden>
          {!title && <div className="nc-title">Aaaaaaaa</div>}
          <div>Aaaaaaa aaaa aaaaaaaa</div>
          <div>Aaaaa aaaaaaa</div>
        </div>
        {showsReminder && note.reminder && (
          <div className="nc-foot">
            <ReminderChip noteId={note.id} reminder={note.reminder} size="sm" />
          </div>
        )}
      </div>
      <span className="nc-lock" aria-hidden>
        <Lock />
      </span>
    </article>
  );
}
