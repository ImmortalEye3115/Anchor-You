// A note is locked by a tag, so it syncs to every app and is in every backup.
// The names must match the web app's and the mobile app's.
export const LOCK_TAGS = {
  lock: 'Hidden (Anchor You)',
  // No longer choices: every title shows, and can be found. The names stay
  // here so tags from before are still kept out of sight and taken off.
  showTitle: 'Show title (Anchor You)',
  searchable: 'Searchable (Anchor You)',
} as const;

export type LockTag = keyof typeof LOCK_TAGS;

export const LOCK_TAG_COLOR = '#90A4AE';
