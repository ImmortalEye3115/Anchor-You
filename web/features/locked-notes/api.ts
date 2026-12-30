import { api } from "@/lib/api/client";
import { unlockHeaders } from "@/lib/api/unlock-tokens";

type UnlockTokens = Record<string, string>;

const NOTES_PER_REQUEST = 200;
// Each note's token travels in the header.
const TOKENS_PER_REQUEST = 20;

async function setLock(
  noteIds: string[],
  isLocked: boolean,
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
        json: { noteIds: batch, isLocked },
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
  token?: string,
): Promise<UnlockTokens> {
  return setLock(noteIds, true, token);
}

/** Without tokens, only for notes that are unlocked in this tab. */
export async function removeLocks(
  noteIds: string[],
  tokens?: UnlockTokens | string,
): Promise<void> {
  await setLock(noteIds, false, tokens);
}
