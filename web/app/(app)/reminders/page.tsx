"use client";

import { useMutation, useQuery } from "@tanstack/react-query";
import { BellOff } from "lucide-react";
import * as React from "react";
import { AppPage, PageTitle } from "@/components/layout/app-page";
import { IconButton } from "@/components/ui/button";
import { EmptyState, LoadFailedState } from "@/components/ui/empty-state";
import { SelectionBar } from "@/components/ui/selection-bar";
import { toast } from "@/components/ui/toast";
import { Tip } from "@/components/ui/tooltip";
import { getNotes, saveNote } from "@/features/notes/api";
import {
  NoSearchResults,
  NoteListActions,
} from "@/features/notes/components/note-list-actions";
import {
  NotesBoard,
  NotesBoardSkeleton,
} from "@/features/notes/components/notes-board";
import { ShareDialog } from "@/features/notes/components/share-dialog";
import { useNoteList } from "@/features/notes/hooks/use-note-list";
import { useRefreshNotes } from "@/features/notes/hooks/use-refresh-notes";
import { reminderGroups } from "@/features/notes/reminder";
import { toReminderInput } from "@/features/notes/save-queue";
import type { Note, NoteReminderInput } from "@/features/notes/types";
import { eachLimited } from "@/lib/each";

const MINUTE_MS = 60_000;

/** The time, so that notes move on to Today and Overdue by themselves. */
function useMinute(): Date {
  const [now, setNow] = React.useState(() => new Date());
  React.useEffect(() => {
    const timer = setInterval(() => setNow(new Date()), MINUTE_MS);
    return () => clearInterval(timer);
  }, []);
  return now;
}

async function setReminder(id: string, reminder: NoteReminderInput | null) {
  const outcome = await saveNote(id, { reminder });
  if (outcome.status !== "saved") throw new Error();
}

export default function RemindersPage() {
  const refresh = useRefreshNotes();
  const now = useMinute();
  const [sharingNote, setSharingNote] = React.useState<Note | null>(null);
  // The same notes as the Notes page, which leaves out the archived ones.
  const { data, isLoading, isError, isFetching, refetch } = useQuery({
    queryKey: ["notes", null],
    queryFn: () => getNotes(),
  });
  const notes = React.useMemo(
    () => (data ?? []).filter((note) => note.reminder),
    [data],
  );
  const loadFailed = isError && !data;
  const soonestFirst = React.useCallback(
    (found: Note[]) =>
      reminderGroups(found, now).flatMap((group) => group.notes),
    [now],
  );
  const list = useNoteList(notes, { order: soonestFirst });

  const removal = useMutation({
    mutationFn: (removed: Note[]) =>
      eachLimited(
        removed.map((note) => note.id),
        (id) => setReminder(id, null),
      ),
    onMutate: () => list.prepareCardMotion(),
    onSuccess: (_, removed) => {
      refresh();
      list.stopPicking();
      toast.success(
        removed.length === 1
          ? "Reminder removed"
          : `${removed.length} reminders removed`,
        {
          undo: async () => {
            list.prepareCardMotion();
            const before = new Map(
              removed.map((note) => [note.id, note.reminder ?? null]),
            );
            try {
              await eachLimited([...before.keys()], (id) =>
                setReminder(id, toReminderInput(before.get(id) ?? null)),
              );
            } catch {
              toast.error("Couldn’t undo that");
            }
            refresh();
          },
        },
      );
    },
    onError: (_, removed) => {
      refresh();
      toast.error(
        `Couldn’t remove the ${removed.length === 1 ? "reminder" : "reminders"}`,
        { retry: () => removal.mutate(removed) },
      );
    },
  });

  const remove = removal.mutate;
  const renderActions = React.useCallback(
    (note: Note) => (
      <Tip label="Remove reminder">
        <IconButton
          size="sm"
          label="Remove reminder"
          onClick={() => remove([note])}
        >
          <BellOff />
        </IconButton>
      </Tip>
    ),
    [remove],
  );

  const hasNotes = notes.length > 0;
  return (
    <>
      <AppPage
        scrollKey="reminders"
        title={
          <PageTitle
            count={isLoading || loadFailed ? undefined : list.visible.length}
          >
            Reminders
          </PageTitle>
        }
        actions={
          hasNotes && (
            <NoteListActions
              list={list}
              placeholder="Search reminders"
              canSort={false}
            />
          )
        }
      >
        <NotesBoardSkeleton loading={isLoading} />
        {loadFailed && (
          <LoadFailedState
            title="Couldn’t load your reminders"
            onRetry={() => refetch()}
            isRetrying={isFetching}
          />
        )}
        {!isLoading && !loadFailed && !hasNotes && (
          <EmptyState illustration="reminders" title="No reminders">
            Use the bell in a note to be reminded of it. It shows up here,
            soonest first.
          </EmptyState>
        )}
        {hasNotes && !list.visible.length && <NoSearchResults list={list} />}
        {list.visible.length > 0 && (
          <NotesBoard
            ref={list.boardRef}
            layout={list.layout}
            picking={list.picking}
            picked={list.picked}
            onPick={list.onPick}
            onShare={setSharingNote}
            renderActions={renderActions}
            showsLockedReminders
            groups={reminderGroups(list.visible, now)}
          />
        )}
      </AppPage>

      <SelectionBar
        open={list.picking}
        count={list.chosen.length}
        total={list.shown.length}
        onToggleAll={list.toggleAll}
        onClose={list.stopPicking}
        actions={[
          {
            key: "remove",
            label: "Remove reminder",
            icon: <BellOff aria-hidden />,
            onClick: () => remove(list.chosen),
          },
        ]}
      />
      {sharingNote && (
        <ShareDialog
          open
          noteId={sharingNote.id}
          title={sharingNote.title}
          onOpenChange={(open) => !open && setSharingNote(null)}
        />
      )}
    </>
  );
}
