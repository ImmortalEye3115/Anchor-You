import { create } from "zustand";

interface HiddenNotesState {
  /** Hidden notes the person proved they may read, until they leave them. */
  unlocked: ReadonlySet<string>;
  /** Set while the password dialog is open. */
  answer: ((isConfirmed: boolean) => void) | null;
  unlock: (noteId: string) => void;
  lock: (noteId: string) => void;
  lockAll: () => void;
  settle: (isConfirmed: boolean) => void;
}

const NONE: ReadonlySet<string> = new Set();

export const useHiddenNotesStore = create<HiddenNotesState>((set, get) => ({
  unlocked: NONE,
  answer: null,
  unlock: (noteId) =>
    set((state) => ({ unlocked: new Set([...state.unlocked, noteId]) })),
  lock: (noteId) =>
    set((state) => ({
      unlocked: new Set([...state.unlocked].filter((id) => id !== noteId)),
    })),
  lockAll: () => set({ unlocked: NONE }),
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
