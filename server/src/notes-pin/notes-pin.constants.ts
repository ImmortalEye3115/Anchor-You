/** One row of the settings table for each account, so nothing is migrated. */
export const notesPinKey = (userId: string) => `notes-pin:${userId}`;

export interface StoredNotesPin {
  hash: string | null;
  /** Asked for in place of the password where there is no system lock. */
  isFallback: boolean;
  /** Locking the first note says once that there can be a PIN. */
  wasOffered: boolean;
  /** Wrong ones in a row. */
  failures: number;
  waitUntil: number;
}

const NO_PIN: StoredNotesPin = {
  hash: null,
  isFallback: false,
  wasOffered: false,
  failures: 0,
  waitUntil: 0,
};

export function readNotesPin(value: string | undefined): StoredNotesPin {
  if (!value) return NO_PIN;
  try {
    return { ...NO_PIN, ...(JSON.parse(value) as Partial<StoredNotesPin>) };
  } catch {
    return NO_PIN;
  }
}

const FREE_TRIES = 5;
const FIRST_WAIT_S = 30;
const LONGEST_WAIT_S = 300;

/** How long to wait after this many wrong ones in a row. */
export function waitAfter(failures: number): number {
  if (failures < FREE_TRIES) return 0;
  return Math.min(
    FIRST_WAIT_S * 2 ** Math.min(failures - FREE_TRIES, 10),
    LONGEST_WAIT_S,
  );
}
