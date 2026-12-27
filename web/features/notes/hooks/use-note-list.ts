"use client";

import { useQuery } from "@tanstack/react-query";
import { useSearchParams } from "next/navigation";
import * as React from "react";
import { searchLockedTitles } from "@/features/locked-notes/api";
import {
  type SortBy,
  type SortOrder,
  usePreferencesStore,
  type ViewMode,
} from "@/features/preferences";
import { useLockReader } from "@/features/tags/hooks";
import { useFlip } from "@/lib/use-flip";
import { deltaToFullPlainText } from "../quill";
import { compareNotes } from "../sort";
import type { Note } from "../types";
import { QUERY_PARAM, urlWithQuery } from "../url-with-query";

const URL_UPDATE_DELAY = 500;

const searchTextByNote = new WeakMap<Note, string>();

function searchTextOf(note: Note) {
  let text = searchTextByNote.get(note);
  if (text === undefined) {
    text = `${note.title}\n${deltaToFullPlainText(note.content)}`.toLowerCase();
    searchTextByNote.set(note, text);
  }
  return text;
}

const NO_NOTES: Note[] = [];

function findAndSort(
  notes: Note[],
  term: string,
  sortBy: SortBy,
  sortOrder: SortOrder,
  /** Whether a search finds a locked note; null for one that isn't. */
  findLocked: (note: Note) => boolean | null,
) {
  const found = term
    ? notes.filter(
        (note) => findLocked(note) ?? searchTextOf(note).includes(term),
      )
    : notes;
  return [...found].sort(compareNotes(sortBy, sortOrder));
}

export function useNoteList(
  notes: Note[],
  {
    pinnedFirst = false,
    order,
    archived,
  }: {
    pinnedFirst?: boolean;
    /** Puts the found notes in an order of the page's own. Keep it stable. */
    order?: (notes: Note[]) => Note[];
    archived?: {
      notes: Note[];
      isSearchOnly: boolean;
      canFold: boolean;
      /** Ignored while searching. */
      isFolded: boolean;
    };
  } = {},
) {
  const { viewMode, sortBy, sortOrder } = usePreferencesStore((s) => s.notes);
  const setNotesPreference = usePreferencesStore((s) => s.setNotesPreference);
  const locks = useLockReader();
  const boardRef = React.useRef<HTMLDivElement>(null);
  const searchRef = React.useRef<HTMLInputElement>(null);
  const flip = useFlip(boardRef);
  const urlQuery = useSearchParams().get(QUERY_PARAM) ?? "";
  const [query, setQueryValue] = React.useState(urlQuery);
  const queryInUrl = React.useRef(urlQuery);
  const urlUpdate = React.useRef<ReturnType<typeof setTimeout>>(undefined);
  const searchedQuery = React.useDeferredValue(query);
  const [picking, setPicking] = React.useState(false);
  const [picked, setPicked] = React.useState<Set<string>>(new Set());
  const lastPick = React.useRef<string | null>(null);

  const term = searchedQuery.trim().toLowerCase();
  // The server looks through titles that this page wasn't given.
  const { data: lockedFound } = useQuery({
    queryKey: ["locked-search", term],
    queryFn: () => searchLockedTitles(term),
    enabled:
      term !== "" &&
      [...notes, ...(archived?.notes ?? [])].some(
        (note) => locks?.isLocked(note) && locks.isSearchable(note),
      ),
  });
  // A locked note is never found by its text, which would tell what is in it.
  const findLocked = React.useCallback(
    (note: Note) =>
      !locks
        ? false
        : locks.isLocked(note)
          ? !!lockedFound?.includes(note.id)
          : null,
    [locks, lockedFound],
  );
  const visible = React.useMemo(() => {
    const found = findAndSort(notes, term, sortBy, sortOrder, findLocked);
    return order ? order(found) : found;
  }, [notes, term, sortBy, sortOrder, findLocked, order]);
  const isSearching = term !== "";
  const hasArchived = !!archived && (isSearching || !archived.isSearchOnly);
  const archivedNotes = (hasArchived && archived?.notes) || NO_NOTES;
  const archivedVisible = React.useMemo(
    () => findAndSort(archivedNotes, term, sortBy, sortOrder, findLocked),
    [archivedNotes, term, sortBy, sortOrder, findLocked],
  );
  const isArchivedFoldable = hasArchived && !!archived?.canFold && !isSearching;
  const isArchivedOpen =
    hasArchived && !(isArchivedFoldable && archived?.isFolded);
  const pinned = React.useMemo(
    () => (pinnedFirst ? visible.filter((n) => n.isPinned) : []),
    [pinnedFirst, visible],
  );
  const others = React.useMemo(
    () => (pinnedFirst ? visible.filter((n) => !n.isPinned) : visible),
    [pinnedFirst, visible],
  );
  const shown = React.useMemo(
    () =>
      pinned.length || isArchivedOpen
        ? [...pinned, ...others, ...(isArchivedOpen ? archivedVisible : [])]
        : others,
    [pinned, others, isArchivedOpen, archivedVisible],
  );
  const shownRef = React.useRef(shown);
  React.useLayoutEffect(() => {
    shownRef.current = shown;
  });

  const writeQueryToUrl = React.useCallback((value: string) => {
    clearTimeout(urlUpdate.current);
    if (value === queryInUrl.current) return;
    queryInUrl.current = value;
    const { pathname, search } = window.location;
    window.history.replaceState(
      null,
      "",
      urlWithQuery(pathname, search, value),
    );
  }, []);

  React.useEffect(() => {
    if (urlQuery === queryInUrl.current) return;
    clearTimeout(urlUpdate.current);
    queryInUrl.current = urlQuery;
    setQueryValue(urlQuery);
  }, [urlQuery]);

  React.useEffect(() => () => clearTimeout(urlUpdate.current), []);

  const stopPicking = React.useCallback(() => {
    setPicking(false);
    setPicked(new Set());
    lastPick.current = null;
  }, []);

  React.useEffect(() => {
    if (!picking) return;
    // An Esc that closed a menu, pop-over or dialog stops there.
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape" && !e.defaultPrevented) stopPicking();
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [picking, stopPicking]);

  React.useEffect(() => {
    const shownIds = new Set(shown.map((note) => note.id));
    setPicked((prev) => {
      const kept = [...prev].filter((id) => shownIds.has(id));
      return kept.length === prev.size ? prev : new Set(kept);
    });
  }, [shown]);

  const isEmpty = notes.length === 0 && archivedNotes.length === 0;
  React.useEffect(() => {
    if (picking && isEmpty) stopPicking();
  }, [picking, isEmpty, stopPicking]);

  const onPick = React.useCallback((id: string, range: boolean) => {
    const ids = shownRef.current.map((n) => n.id);
    const from = lastPick.current ? ids.indexOf(lastPick.current) : -1;
    const to = ids.indexOf(id);
    lastPick.current = id;
    setPicking(true);
    setPicked((prev) => {
      const next = new Set(prev);
      if (range && from >= 0 && to >= 0)
        for (const rangeId of ids.slice(
          Math.min(from, to),
          Math.max(from, to) + 1,
        ))
          next.add(rangeId);
      else if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  }, []);

  const toggleAll = () =>
    setPicked(
      picked.size === shown.length
        ? new Set()
        : new Set(shown.map((n) => n.id)),
    );
  const chosen = shown.filter((n) => picked.has(n.id));

  return {
    boardRef,
    searchRef,
    prepareCardMotion: flip.prepare,
    query,
    setQuery: (value: string) => {
      flip.prepare();
      setQueryValue(value);
      clearTimeout(urlUpdate.current);
      urlUpdate.current = setTimeout(
        () => writeQueryToUrl(value),
        URL_UPDATE_DELAY,
      );
    },
    flushQueryToUrl: () => writeQueryToUrl(query),
    layout: viewMode,
    setLayout: (layout: ViewMode) => {
      flip.prepare();
      setNotesPreference("viewMode", layout);
    },
    sortBy,
    sortOrder,
    setSort: (by: SortBy, order: SortOrder) => {
      flip.prepare();
      setNotesPreference("sortBy", by);
      setNotesPreference("sortOrder", order);
    },
    visible,
    pinned,
    others,
    isSearching,
    hasArchived,
    archived: archivedVisible,
    isArchivedFoldable,
    isArchivedOpen,
    shown,
    picking,
    togglePicking: () => (picking ? stopPicking() : setPicking(true)),
    picked,
    chosen,
    onPick,
    toggleAll,
    stopPicking,
  };
}

export type NoteList = ReturnType<typeof useNoteList>;
