"use client";

import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeft, Lock } from "lucide-react";
import { useRouter } from "next/navigation";
import * as React from "react";
import { Button } from "@/components/ui/button";
import { getNote } from "@/features/notes/api";
import type { Note } from "@/features/notes/types";
import { useIsHidden } from "@/features/tags/hooks";
import { askToUnlock, useHiddenNotesStore } from "./store";

const LOCKS_AFTER_AWAY = 5 * 60 * 1000;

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
  const lock = useHiddenNotesStore((s) => s.lock);
  // A note that can't be read has nothing to guard; its page says why.
  const isKnown = isError ? !note || !!isHiddenNote : !!note && !!isHiddenNote;
  const isLocked = isKnown && !!note && !!isHiddenNote?.(note) && !isUnlocked;
  const isOpen = isKnown && !isLocked;
  const [wasOpened, setWasOpened] = React.useState(isOpen);
  if (isOpen && !wasOpened) setWasOpened(true);

  React.useEffect(() => () => lock(noteId), [lock, noteId]);

  React.useEffect(() => {
    let timer: ReturnType<typeof setTimeout> | undefined;
    const onVisibility = () => {
      clearTimeout(timer);
      if (document.hidden)
        timer = setTimeout(() => lock(noteId), LOCKS_AFTER_AWAY);
    };
    document.addEventListener("visibilitychange", onVisibility);
    return () => {
      clearTimeout(timer);
      document.removeEventListener("visibilitychange", onVisibility);
    };
  }, [lock, noteId]);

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
