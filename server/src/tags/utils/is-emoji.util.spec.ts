import { describe, expect, it } from 'vitest';
import { isEmoji } from './is-emoji.util';

describe('isEmoji', () => {
  it.each(['🛒', '❤️', '👩🏽‍🚀', '🇦🇺', '1️⃣', '🏴󠁧󠁢󠁥󠁮󠁧󠁿'])('takes %s', (emoji) => {
    expect(isEmoji(emoji)).toBe(true);
  });

  it.each(['', '#', 'a', '1', '🛒🛒', '🛒 ', 'x🛒', null, 5])(
    'refuses %j',
    (value) => {
      expect(isEmoji(value)).toBe(false);
    },
  );
});
