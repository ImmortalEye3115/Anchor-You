import { type QueryClient, queryOptions } from "@tanstack/react-query";
import { getArchivedNotes } from "./api";
import type { Note } from "./types";

export const archivedNotesQuery = queryOptions({
  queryKey: ["notes", "archived"],
  queryFn: getArchivedNotes,
});

/** Tells the lists at once, so a note that locks now locks the right way. */
export function cacheTagIds(
  queryClient: QueryClient,
  noteId: string,
  tagIds: string[],
) {
  const tag = (note: Note): Note =>
    note.id === noteId ? { ...note, tagIds } : note;
  queryClient.setQueriesData<Note[] | Note>({ queryKey: ["notes"] }, (data) =>
    Array.isArray(data) ? data.map(tag) : data?.id ? tag(data) : data,
  );
}

export function cacheSavedNote(queryClient: QueryClient, note: Note) {
  queryClient.setQueryData(["notes", note.id], note);
  queryClient.setQueriesData<Note[]>({ queryKey: ["notes"] }, (list) =>
    Array.isArray(list)
      ? list.map((listed) => (listed.id === note.id ? note : listed))
      : list,
  );
}
