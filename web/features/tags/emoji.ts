export type EmojiItem = [emoji: string, name: string, words: string];
export type EmojiGroup = [name: string, items: EmojiItem[]];

const PICTURE =
  /^(?:\p{Extended_Pictographic}|\p{Regional_Indicator}{2}|[0-9#*]\uFE0F?\u20E3)/u;

/** The text when it is one emoji and nothing else, as the server takes it. */
export function readEmoji(text: string): string | null {
  const typed = text.trim();
  if (!PICTURE.test(typed) || typed.length > 32) return null;
  const characters = new Intl.Segmenter("en", { granularity: "grapheme" });
  return [...characters.segment(typed)].length === 1 ? typed : null;
}

/** The emoji whose words begin with what was typed, best matches first. */
export function searchEmoji(groups: EmojiGroup[], text: string): EmojiItem[] {
  const typed = text.toLowerCase().split(/\s+/).filter(Boolean);
  if (!typed.length) return [];
  const term = typed.join(" ");
  const found: { item: EmojiItem; rank: number }[] = [];
  for (const [, items] of groups)
    for (const item of items) {
      const name = item[1].toLowerCase();
      const words = `${name} ${item[2]}`.toLowerCase().split(/[\s:,-]+/);
      if (!typed.every((part) => words.some((word) => word.startsWith(part))))
        continue;
      const inName = typed.every((part) =>
        name.split(/[\s:,-]+/).some((word) => word.startsWith(part)),
      );
      found.push({
        item,
        rank: name === term ? 0 : name.startsWith(term) ? 1 : inName ? 2 : 3,
      });
    }
  return found.sort((a, b) => a.rank - b.rank).map(({ item }) => item);
}
