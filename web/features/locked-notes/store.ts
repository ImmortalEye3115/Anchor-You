import { create } from "zustand";
import { usePreferencesStore } from "@/features/preferences";
import {
  dropUnlockToken,
  keepUnlockToken,
  stopReading,
} from "@/lib/api/unlock-tokens";
import { plural } from "@/lib/utils";

export interface PasswordQuestion {
  title: string;
  description?: string;
  /** Only shown when it is the password that is asked for. */
  passwordDescription?: string;
  confirmLabel: string;
  /** Locked notes, which the PIN opens, and not the rest of the account. */
  isForNotes?: boolean;
  /** Opens this one note; without it, all of what is asked for. */
  noteId?: string;
}

interface LocksState {
  /** Locked notes the person proved they may read. */
  unlocked: ReadonlySet<string>;
  /** Just locked, while their page is still closing. */
  closing: ReadonlySet<string>;
  isLockingSoon: boolean;
  question: PasswordQuestion | null;
  answer: ((unlockToken: string | null) => void) | null;
  unlock: (noteId: string, unlockToken: string) => void;
  relock: (noteId: string) => void;
  relockAll: () => void;
  /** The note has no lock any more, so there is nothing to put back. */
  release: (noteId: string) => void;
  setClosing: (noteId: string, isClosing: boolean) => void;
  settle: (unlockToken: string | null) => void;
}

const NONE: ReadonlySet<string> = new Set();

const MINUTE = 60 * 1000;
export const WARNING_TIME = MINUTE;

let lastUsed = 0;
let timer: ReturnType<typeof setTimeout> | undefined;

const lockAfter = () => usePreferencesStore.getState().locks.lockAfter * MINUTE;

/** Shorter for a wait of a minute, or the notice would never leave. */
const warningTime = () => Math.min(WARNING_TIME, lockAfter() / 2);

/** The time until the unlocked notes lock, in whole seconds. */
export const secondsLeft = () =>
  Math.max(1, Math.ceil((lastUsed + lockAfter() - Date.now()) / 1000));

/**
 * Locks everything once nobody has used the app for a while, and warns before.
 * A sleeping computer stops timers, so this goes by the clock and also runs
 * when the tab is shown again.
 */
export function checkIdleTime(): void {
  clearTimeout(timer);
  const { unlocked, isLockingSoon, relockAll } = useLocksStore.getState();
  if (!unlocked.size) {
    if (isLockingSoon) useLocksStore.setState({ isLockingSoon: false });
    return;
  }
  const left = lastUsed + lockAfter() - Date.now();
  if (left <= 0) {
    relockAll();
    return;
  }
  const isSoon = left <= warningTime();
  if (isSoon !== isLockingSoon)
    useLocksStore.setState({ isLockingSoon: isSoon });
  timer = setTimeout(checkIdleTime, isSoon ? left : left - warningTime());
}

/** Someone is using the app: the wait before it locks starts again. */
export function noteUse(): void {
  const { unlocked, isLockingSoon } = useLocksStore.getState();
  if (!unlocked.size) return;
  const now = Date.now();
  // Waking up after the time was over is not use of what was open.
  if (now - lastUsed >= lockAfter()) {
    checkIdleTime();
    return;
  }
  lastUsed = now;
  if (isLockingSoon) checkIdleTime();
}

type RelockListener = (noteId: string) => void;
const relockListeners = new Set<RelockListener>();

export function onRelock(listener: RelockListener): () => void {
  relockListeners.add(listener);
  return () => relockListeners.delete(listener);
}

function closed(noteId: string) {
  stopReading(noteId);
  for (const listener of relockListeners) listener(noteId);
}

const without = (ids: ReadonlySet<string>, id: string) =>
  new Set([...ids].filter((other) => other !== id));

export const useLocksStore = create<LocksState>((set, get) => ({
  unlocked: NONE,
  closing: NONE,
  isLockingSoon: false,
  question: null,
  answer: null,
  unlock: (noteId, unlockToken) => {
    keepUnlockToken(noteId, unlockToken);
    lastUsed = Date.now();
    set((state) => ({ unlocked: new Set([...state.unlocked, noteId]) }));
    checkIdleTime();
  },
  relock: (noteId) => {
    if (!get().unlocked.has(noteId)) return;
    set((state) => ({ unlocked: without(state.unlocked, noteId) }));
    closed(noteId);
    checkIdleTime();
  },
  relockAll: () => {
    const { unlocked } = get();
    clearTimeout(timer);
    set({ unlocked: NONE, isLockingSoon: false });
    unlocked.forEach(closed);
  },
  release: (noteId) => {
    dropUnlockToken(noteId);
    set((state) => ({ unlocked: without(state.unlocked, noteId) }));
    checkIdleTime();
  },
  setClosing: (noteId, isClosing) =>
    set(({ closing }) => ({
      closing: isClosing
        ? new Set([...closing, noteId])
        : without(closing, noteId),
    })),
  settle: (unlockToken) => {
    const { answer } = get();
    set({ question: null, answer: null });
    answer?.(unlockToken);
  },
}));

/** Asks for the password or the PIN; null when the person closes it. */
export function askForPassword(
  question: PasswordQuestion,
): Promise<string | null> {
  useLocksStore.getState().settle(null);
  return new Promise((resolve) =>
    useLocksStore.setState({ question, answer: resolve }),
  );
}

export async function askToUnlock(noteId: string): Promise<boolean> {
  const { lockAfter: minutes } = usePreferencesStore.getState().locks;
  const token = await askForPassword({
    isForNotes: true,
    noteId,
    title: "Unlock note",
    description: `Will lock again after ${plural(minutes, "minute")} of inactivity, or when you close or reload this tab.`,
    confirmLabel: "Unlock",
  });
  if (!token) return false;
  useLocksStore.getState().unlock(noteId, token);
  return true;
}
