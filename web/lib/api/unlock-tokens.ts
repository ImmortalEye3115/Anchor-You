/** What the password opened, for this tab only: a reload forgets it all. */

const HEADER = "X-Anchor-Unlock";
// Servers and proxies refuse very long headers.
const MOST_SENT = 25;

const tokens = new Map<string, { token: string; canRead: boolean }>();

export function keepUnlockToken(noteId: string, token: string): void {
  tokens.set(noteId, { token, canRead: true });
}

/** The note is locked again; what was typed last may still be on its way. */
export function stopReading(noteId: string): void {
  const entry = tokens.get(noteId);
  if (entry) entry.canRead = false;
}

export function dropUnlockToken(noteId: string): void {
  tokens.delete(noteId);
}

export const unlockHeaders = (list: readonly string[]) =>
  list.length ? { [HEADER]: list.slice(0, MOST_SENT).join(",") } : undefined;

/** Adds what the request may need, unless it brings its own. */
export function addUnlockTokens(
  headers: Headers,
  method: string,
  url: string,
): void {
  if (!tokens.size || headers.has(HEADER)) return;
  const isRead = method === "GET";
  const noteId = /\/api\/notes\/([^/?]+)/.exec(url)?.[1];
  const own = noteId === undefined ? undefined : tokens.get(noteId);
  const sent = own ? [own] : [...tokens.values()];
  const list = sent
    .filter((entry) => entry.canRead || !isRead)
    .map((entry) => entry.token);
  if (list.length) headers.set(HEADER, list.slice(-MOST_SENT).join(","));
}
