import { api } from "@/lib/api/client";
import { unlockHeaders } from "@/lib/api/unlock-tokens";

export interface LockOptions {
  /** The title stays readable on the card. */
  showTitle: boolean;
  /** A search finds the note, by its title only. */
  isSearchable: boolean;
}

type UnlockTokens = Record<string, string>;

const NOTES_PER_REQUEST = 200;
// Each note's token travels in the header.
const TOKENS_PER_REQUEST = 20;

async function setLock(
  noteIds: string[],
  lock: { isLocked: boolean } & Partial<LockOptions>,
  tokens?: UnlockTokens | string,
): Promise<UnlockTokens> {
  const size =
    typeof tokens === "object" ? TOKENS_PER_REQUEST : NOTES_PER_REQUEST;
  const opened: UnlockTokens = {};
  for (let i = 0; i < noteIds.length; i += size) {
    const batch = noteIds.slice(i, i + size);
    const sent =
      typeof tokens === "object"
        ? batch.flatMap((id) => tokens[id] ?? [])
        : tokens
          ? [tokens]
          : [];
    const { unlockTokens } = await api
      .put("api/locks", {
        json: { noteIds: batch, ...lock },
        headers: unlockHeaders(sent),
      })
      .json<{ unlockTokens: UnlockTokens }>();
    Object.assign(opened, unlockTokens);
  }
  return opened;
}

/** Returns what undoes it without the password, since the notes were open. */
export function lockNotes(
  noteIds: string[],
  options: LockOptions,
  token?: string,
): Promise<UnlockTokens> {
  return setLock(noteIds, { isLocked: true, ...options }, token);
}

/** Without tokens, only for notes that are unlocked in this tab. */
export async function removeLocks(
  noteIds: string[],
  tokens?: UnlockTokens | string,
): Promise<void> {
  await setLock(noteIds, { isLocked: false }, tokens);
}

export async function searchLockedTitles(term: string): Promise<string[]> {
  const { noteIds } = await api
    .get("api/locks/search", { searchParams: { q: term } })
    .json<{ noteIds: string[] }>();
  return noteIds;
}

interface AccountPreferences {
  lockShowsTitle: boolean;
  lockIsSearchable: boolean;
}

export async function getLockDefaults(): Promise<LockOptions> {
  const saved = await api.get("api/preferences").json<AccountPreferences>();
  return {
    showTitle: saved.lockShowsTitle,
    isSearchable: saved.lockIsSearchable,
  };
}

export async function saveLockDefaults(options: LockOptions): Promise<void> {
  await api.patch("api/preferences", {
    json: {
      lockShowsTitle: options.showTitle,
      lockIsSearchable: options.isSearchable,
    },
  });
}
