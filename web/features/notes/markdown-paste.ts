const FENCE = /^ {0,3}(?:```|~~~)/m;
const LINK = /\[[^\]\n]+\]\(https?:\/\/[^)\s]+\)/;
// A lone "# " line may be a script's comment, so it needs a blank line after it.
const HEADING =
  /^ {0,3}(?:#{2,6}[ \t]+\S|#[ \t]+\S.*(?:\n[ \t]*(?:\n|$)|$(?![\s\S])))/m;
const LIST_ITEM = /^[ \t]*(?:[-*+]|\d{1,9}[.)])[ \t]+\S/;
const RICH_HTML =
  /data-anchor-copy|<(?:h[1-6]|li|blockquote|strong|b|em|a)[\s>]/i;

/** Whether pasted text is markdown source, not formatted text or code. */
export function isMarkdownPaste(text = "", html = ""): boolean {
  if (!text.trim() || RICH_HTML.test(html) || text.startsWith("#!"))
    return false;
  if (FENCE.test(text) || HEADING.test(text) || LINK.test(text)) return true;
  const lines = text.split("\n").filter((line) => line.trim());
  return lines.length > 1 && lines.every((line) => LIST_ITEM.test(line));
}
