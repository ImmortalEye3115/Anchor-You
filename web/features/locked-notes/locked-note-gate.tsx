"use client";

import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeft, Lock } from "lucide-react";
import { useRouter } from "next/navigation";
import * as React from "react";
import { Button } from "@/components/ui/button";
import { getNote } from "@/features/notes/api";
import type { Note } from "@/features/notes/types";
import { useLockReader } from "@/features/tags/hooks";
import { canGoBackInApp } from "@/lib/app-history";
import { askToUnlock, useLocksStore } from "./store";

/** Stands in front of the note, whether a card, a link or a reload opened it. */
export function LockedNoteGate({
  noteId,
  children,
}: {
  noteId: string;
  children: React.ReactNode;
}) {
  const router = useRouter();
  const queryClient = useQueryClient();
  const locks = useLockReader();
  const { data: note, isError } = useQuery({
    queryKey: ["notes", noteId],
    queryFn: () => getNote(noteId),
    placeholderData: () =>
      queryClient
        .getQueriesData<Note[] | Note>({ queryKey: ["notes"] })
        .flatMap(([, data]) => (Array.isArray(data) ? data : []))
        .find((listed) => listed.id === noteId),
  });
  const isUnlocked = useLocksStore((s) => s.unlocked.has(noteId));
  const isClosing = useLocksStore((s) => s.closing.has(noteId));
  // A note that can't be read has nothing to guard; its page says why.
  const isKnown = isError ? !note || !!locks : !!note && !!locks;
  const isLocked =
    isKnown &&
    !!note &&
    (note.isWithheld || !!locks?.isLocked(note)) &&
    !isUnlocked &&
    !isClosing;
  // Unlocked, but the words are still on their way.
  const isWaiting = isUnlocked && !!note?.isWithheld;
  const isOpen = isKnown && !isLocked && !isWaiting;
  const [wasOpened, setWasOpened] = React.useState(isOpen);
  if (isOpen && !wasOpened) setWasOpened(true);

  const wasAsked = React.useRef(false);
  const isLockedWhileOpen = isLocked && wasOpened;
  React.useEffect(() => {
    if (!isLocked || wasAsked.current) return;
    wasAsked.current = true;
    if (!isLockedWhileOpen) void askToUnlock(noteId);
    else if (canGoBackInApp()) router.back();
    else router.replace("/notes");
  }, [isLocked, isLockedWhileOpen, noteId, router]);

  return (
    <>
      {/* Kept until the page closes, so nothing being written is lost. */}
      {wasOpened && (
        <div style={{ display: isLocked ? "none" : "contents" }}>
          {children}
        </div>
      )}
      {isLocked && !wasOpened && (
        <div className="grid min-h-[70dvh] place-items-center p-6">
          <div className="grid justify-items-center gap-4 text-center">
            <Lock aria-hidden className="size-10 text-accent-strong" />
            <h1 className="m-0 text-heading">Locked note</h1>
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
