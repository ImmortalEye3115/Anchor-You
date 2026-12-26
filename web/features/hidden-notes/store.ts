import { create } from "zustand";

interface HiddenNotesState {
  /** Hidden notes the person proved they may read. */
  unlocked: ReadonlySet<string>;
  /** Set while the password dialog is open. */
  answer: ((isConfirmed: boolean) => void) | null;
  /** Unlocks the note, or starts its ten minutes again. */
  unlock: (noteId: string) => void;
  lock: (noteId: string) => void;
  lockAll: () => void;
  settle: (isConfirmed: boolean) => void;
}

const NONE: ReadonlySet<string> = new Set();

export const STAYS_UNLOCKED = 10 * 60 * 1000;

const locksAt = new Map<string, number>();
let timer: ReturnType<typeof setTimeout> | undefined;

/**
 * Locks the notes whose time is up. A sleeping computer stops timers, so this
 * goes by the clock and also runs when the tab is shown again.
 */
export function lockExpired(): void {
  clearTimeout(timer);
  const now = Date.now();
  for (const [noteId, time] of locksAt)
    if (time <= now) useHiddenNotesStore.getState().lock(noteId);
  if (locksAt.size)
    timer = setTimeout(lockExpired, Math.min(...locksAt.values()) - now);
}

export const useHiddenNotesStore = create<HiddenNotesState>((set, get) => ({
  unlocked: NONE,
  answer: null,
  unlock: (noteId) => {
    locksAt.set(noteId, Date.now() + STAYS_UNLOCKED);
    if (!get().unlocked.has(noteId))
      set((state) => ({ unlocked: new Set([...state.unlocked, noteId]) }));
    lockExpired();
  },
  lock: (noteId) => {
    locksAt.delete(noteId);
    set((state) => ({
      unlocked: new Set([...state.unlocked].filter((id) => id !== noteId)),
    }));
  },
  lockAll: () => {
    locksAt.clear();
    clearTimeout(timer);
    set({ unlocked: NONE });
  },
  settle: (isConfirmed) => {
    const { answer } = get();
    set({ answer: null });
    answer?.(isConfirmed);
  },
}));

/** Opens the password dialog; false when the person closes it. */
export function askForPassword(): Promise<boolean> {
  useHiddenNotesStore.getState().settle(false);
  return new Promise((resolve) =>
    useHiddenNotesStore.setState({ answer: resolve }),
  );
}

export async function askToUnlock(noteId: string): Promise<boolean> {
  if (!(await askForPassword())) return false;
  useHiddenNotesStore.getState().unlock(noteId);
  return true;
}
