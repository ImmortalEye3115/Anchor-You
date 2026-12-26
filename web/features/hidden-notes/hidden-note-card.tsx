"use client";

import { Check, Lock } from "lucide-react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import type { Note } from "@/features/notes/types";
import { cn } from "@/lib/utils";
import { askToUnlock, lockExpired, useHiddenNotesStore } from "./store";

/**
 * A hidden note's card. The words under the frost are made up, so nothing of
 * the note is in the page.
 */
export function HiddenNoteCard({
  note,
  picking,
  picked,
  onPick,
}: {
  note: Note;
  picking?: boolean;
  picked?: boolean;
  onPick?: (noteId: string, range: boolean) => void;
}) {
  const router = useRouter();
  const href = `/notes/${note.id}`;
  return (
    <article
      data-note={note.background ?? ""}
      data-flip={note.id}
      aria-label="Hidden note"
      className={cn("nc nc-hidden", picked && "picked")}
    >
      <Link
        href={href}
        aria-label="Hidden note"
        className="nc-link absolute inset-0 z-2 rounded-[inherit] outline-none"
        onClick={async (e) => {
          e.preventDefault();
          if (picking || e.metaKey || e.ctrlKey || e.shiftKey) {
            window.getSelection()?.removeAllRanges();
            onPick?.(note.id, e.shiftKey);
            return;
          }
          lockExpired();
          const { unlocked } = useHiddenNotesStore.getState();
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
          aria-label="Select hidden note"
          aria-pressed={!!picked}
          onClick={(e) => {
            e.stopPropagation();
            onPick(note.id, e.shiftKey);
          }}
        >
          <Check aria-hidden />
        </button>
      )}
      <div className="nc-in" aria-hidden>
        <div className="nc-title">Aaaaaaaa</div>
        <div>Aaaaaaa aaaa aaaaaaaa</div>
        <div>Aaaaa aaaaaaa</div>
      </div>
      <span className="nc-lock" aria-hidden>
        <Lock />
      </span>
    </article>
  );
}
