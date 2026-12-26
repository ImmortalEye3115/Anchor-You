"use client";

import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeft, Lock } from "lucide-react";
import { useRouter } from "next/navigation";
import * as React from "react";
import { Button } from "@/components/ui/button";
import { getNote } from "@/features/notes/api";
import type { Note } from "@/features/notes/types";
import { useIsHidden } from "@/features/tags/hooks";
import { askToUnlock, lockExpired, useHiddenNotesStore } from "./store";

/** Stands in front of the note, whether a card, a link or a reload opened it. */
export function HiddenNoteGate({
  noteId,
  children,
}: {
  noteId: string;
  children: React.ReactNode;
}) {
  const router = useRouter();
  const queryClient = useQueryClient();
  const isHiddenNote = useIsHidden();
  const { data: note, isError } = useQuery({
    queryKey: ["notes", noteId],
    queryFn: () => getNote(noteId),
    placeholderData: () =>
      queryClient
        .getQueriesData<Note[] | Note>({ queryKey: ["notes"] })
        .flatMap(([, data]) => (Array.isArray(data) ? data : []))
        .find((listed) => listed.id === noteId),
  });
  const isUnlocked = useHiddenNotesStore((s) => s.unlocked.has(noteId));
  const unlock = useHiddenNotesStore((s) => s.unlock);
  // A note that can't be read has nothing to guard; its page says why.
  const isKnown = isError ? !note || !!isHiddenNote : !!note && !!isHiddenNote;
  const isLocked = isKnown && !!note && !!isHiddenNote?.(note) && !isUnlocked;
  const isOpen = isKnown && !isLocked;
  const [wasOpened, setWasOpened] = React.useState(isOpen);
  if (isOpen && !wasOpened) setWasOpened(true);

  // Using the note keeps it open; its ten minutes start with the last touch.
  React.useEffect(() => {
    if (!isUnlocked) return;
    const keepOpen = () => unlock(noteId);
    const onVisibility = () => lockExpired();
    document.addEventListener("keydown", keepOpen, true);
    document.addEventListener("pointerdown", keepOpen, true);
    document.addEventListener("visibilitychange", onVisibility);
    return () => {
      document.removeEventListener("keydown", keepOpen, true);
      document.removeEventListener("pointerdown", keepOpen, true);
      document.removeEventListener("visibilitychange", onVisibility);
    };
  }, [isUnlocked, noteId, unlock]);

  const wasAsked = React.useRef(false);
  React.useEffect(() => {
    if (!isLocked || wasAsked.current) return;
    wasAsked.current = true;
    void askToUnlock(noteId);
  }, [isLocked, noteId]);

  return (
    <>
      {/* Kept once opened, so nothing being written is lost. */}
      {wasOpened && (
        <div style={{ display: isOpen ? "contents" : "none" }}>{children}</div>
      )}
      {isLocked && (
        <div className="grid min-h-[70dvh] place-items-center p-6">
          <div className="grid justify-items-center gap-4 text-center">
            <Lock aria-hidden className="size-10 text-accent-strong" />
            <h1 className="m-0 text-heading">Hidden note</h1>
            <div className="flex gap-2">
              <Button variant="quiet" onClick={() => router.push("/notes")}>
                <ArrowLeft aria-hidden />
                All notes
              </Button>
              <Button onClick={() => void askToUnlock(noteId)}>Unlock</Button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
