/**
 * Writes the emoji that a tag can be given, with the words to find them by,
 * for both apps. Run it after `npm install --no-save emojibase-data@18`:
 *
 *     node design/build/emoji.mjs <path to emojibase-data>
 *
 * The names are from emojibase-data (MIT License) and Unicode's CLDR.
 */
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const source = process.argv[2];
if (!source) throw new Error("Needs the path to emojibase-data");

// Newer ones are empty boxes on many computers and phones.
const NEWEST = 15;
const GROUPS = [
  ["Smileys", 0],
  ["People", 1],
  ["Animals and nature", 3],
  ["Food and drink", 4],
  ["Travel and places", 5],
  ["Activities", 6],
  ["Objects", 7],
  ["Symbols", 8],
  ["Flags", 9],
];

const all = JSON.parse(readFileSync(join(source, "en/data.json"), "utf8"));
const groups = GROUPS.map(([name, group]) => [
  name,
  all
    .filter((item) => item.group === group && item.version <= NEWEST)
    .sort((a, b) => a.order - b.order)
    .map(({ emoji, label, tags = [] }) => [
      emoji,
      label,
      tags.filter((tag) => !label.includes(tag)).join(" "),
    ]),
]);
const json = `${JSON.stringify(groups)}\n`;
for (const target of ["web/lib/design/emoji.json", "mobile/assets/emoji.json"])
  writeFileSync(join(import.meta.dirname, "../..", target), json);
console.log(groups.map(([name, list]) => `${name}: ${list.length}`).join("\n"));
