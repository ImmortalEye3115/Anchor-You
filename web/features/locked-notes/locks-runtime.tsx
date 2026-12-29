"use client";

import { type QueryClient, useQueryClient } from "@tanstack/react-query";
import * as React from "react";
import { toast } from "@/components/ui/toast";
import { hasUnsentText, savesSettled } from "@/features/notes/save-queues";
import type { Note } from "@/features/notes/types";
import { useLockReader } from "@/features/tags/hooks";
import { dropUnlockToken } from "@/lib/api/unlock-tokens";
import { plural } from "@/lib/utils";
import { PasswordDialog } from "./password-dialog";
import {
  checkIdleTime,
  noteUse,
  onRelock,
  secondsLeft,
  useLocksStore,
} from "./store";

const LOCKING_SOON = "locking-soon";

const USES = ["pointermove", "pointerdown", "keydown", "wheel", "touchmove"];

/** For the page to close and hand over the last words typed. */
const CLOSING_TIME = 1500;

const wait = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

type ShowsTitle = (note: Note) => boolean;

/** Takes the note's words out of the page's memory, but a title that shows. */
function forgetText(
  queryClient: QueryClient,
  noteId: string,
  showsTitle: ShowsTitle,
) {
  const cover = (note: Note): Note =>
    note.id === noteId
      ? {
          ...note,
          title: showsTitle(note) ? note.title : "",
          content: null,
          attachmentCount: 0,
          imagePreviewIds: [],
          isWithheld: true,
        }
      : note;
  queryClient.setQueriesData<Note[] | Note>({ queryKey: ["notes"] }, (data) =>
    Array.isArray(data) ? data.map(cover) : data && cover(data),
  );
  for (const key of ["attachments", "attachment-file", "note-revisions"])
    queryClient.removeQueries({ queryKey: [key, noteId], type: "inactive" });
}

async function closeLocked(
  queryClient: QueryClient,
  noteId: string,
  showsTitle: ShowsTitle,
) {
  const isLockedStill = () => !useLocksStore.getState().unlocked.has(noteId);
  forgetText(queryClient, noteId, showsTitle);
  void queryClient.invalidateQueries({ queryKey: ["notes"] });
  do {
    await wait(CLOSING_TIME);
    await savesSettled(noteId);
  } while (hasUnsentText(noteId));
  if (!isLockedStill()) return;
  dropUnlockToken(noteId);
  forgetText(queryClient, noteId, showsTitle);
  void queryClient.invalidateQueries({ queryKey: ["notes"] });
}

const lockingIn = (seconds: number) =>
  `Locking your notes in ${plural(seconds, "second")}`;

function Countdown() {
  const [seconds, setSeconds] = React.useState(secondsLeft);
  React.useEffect(() => {
    const timer = setInterval(() => setSeconds(secondsLeft()), 250);
    return () => clearInterval(timer);
  }, []);
  return <span className="tabular-nums">{lockingIn(seconds)}</span>;
}

/** Watches for use, warns, and clears up after notes that lock. */
export function LocksRuntime() {
  const queryClient = useQueryClient();
  const hasUnlocked = useLocksStore((s) => s.unlocked.size > 0);
  const isLockingSoon = useLocksStore((s) => s.isLockingSoon);

  const locks = useLockReader();
  const locksRef = React.useRef(locks);
  React.useLayoutEffect(() => {
    locksRef.current = locks;
  });

  React.useEffect(
    () =>
      onRelock(
        (noteId) =>
          void closeLocked(
            queryClient,
            noteId,
            (note) => !!locksRef.current?.showsTitle(note),
          ),
      ),
    [queryClient],
  );

  React.useEffect(
    () =>
      useLocksStore.subscribe(({ unlocked }, { unlocked: before }) => {
        if ([...unlocked].some((noteId) => !before.has(noteId)))
          void queryClient.invalidateQueries({ queryKey: ["notes"] });
      }),
    [queryClient],
  );

  React.useEffect(() => {
    if (!hasUnlocked) return;
    const options = { capture: true, passive: true };
    for (const use of USES) document.addEventListener(use, noteUse, options);
    document.addEventListener("scroll", noteUse, options);
    document.addEventListener("visibilitychange", checkIdleTime);
    window.addEventListener("focus", checkIdleTime);
    return () => {
      for (const use of USES)
        document.removeEventListener(use, noteUse, options);
      document.removeEventListener("scroll", noteUse, options);
      document.removeEventListener("visibilitychange", checkIdleTime);
      window.removeEventListener("focus", checkIdleTime);
    };
  }, [hasUnlocked]);

  React.useEffect(() => {
    if (!isLockingSoon) return;
    toast.info(lockingIn(secondsLeft()), {
      id: LOCKING_SOON,
      shown: <Countdown />,
      duration: Number.POSITIVE_INFINITY,
      action: { label: "Stay unlocked", onClick: noteUse },
    });
    return () => toast.dismiss(LOCKING_SOON);
  }, [isLockingSoon]);

  // Signing out takes this off the page, and locks everything.
  React.useEffect(() => () => useLocksStore.getState().relockAll(), []);

  return <PasswordDialog />;
}
