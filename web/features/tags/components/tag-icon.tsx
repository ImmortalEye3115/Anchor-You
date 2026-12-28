import { Hash } from "lucide-react";

/** The tag's emoji, or the “#” in the size its place gives an svg. */
export function TagIcon({
  emoji,
  size,
}: {
  emoji?: string | null;
  /** Of the emoji, in pixels. */
  size: number;
}) {
  if (!emoji) return <Hash />;
  return (
    <span
      className="emoji grid place-items-center leading-none"
      // Emoji are drawn wider than their font size.
      style={{ fontSize: size, width: size * 1.25, height: size }}
    >
      {emoji}
    </span>
  );
}
