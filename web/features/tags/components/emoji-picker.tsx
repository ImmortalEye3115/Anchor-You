"use client";

import { useQuery } from "@tanstack/react-query";
import { Hash } from "lucide-react";
import * as React from "react";
import { Input } from "@/components/ui/input";
import { cn } from "@/lib/utils";
import {
  type EmojiGroup,
  type EmojiItem,
  readEmoji,
  searchEmoji,
} from "../emoji";

const gridClass = "grid grid-cols-[repeat(auto-fill,minmax(38px,1fr))]";
const cellClass =
  "grid h-9.5 cursor-pointer place-items-center rounded-md bg-transparent p-0 text-[22px] leading-none hover:bg-note-surface focus-visible:outline-2 focus-visible:outline-ring focus-visible:-outline-offset-2 aria-pressed:bg-note-surface aria-pressed:shadow-[inset_0_0_0_1.5px_var(--accent-strong)]";
const headingClass =
  "sticky top-0 z-1 m-0 bg-card py-1.5 font-semibold text-caption text-muted-foreground";

/** The arrows go over the grid as it looks; Tab goes past it. */
function moveInGrid(event: React.KeyboardEvent<HTMLElement>) {
  if (!/^(Arrow|Home$|End$)/.test(event.key)) return;
  const cells = [
    ...event.currentTarget.querySelectorAll<HTMLElement>("[data-emoji]"),
  ];
  const at = cells.indexOf(document.activeElement as HTMLElement);
  if (at < 0) return;
  event.preventDefault();
  const from = cells[at].getBoundingClientRect();
  const inColumn = (cell: HTMLElement) =>
    Math.abs(cell.getBoundingClientRect().left - from.left) < 4;
  const nextOf = (key: string) => {
    if (key === "ArrowLeft") return cells[at - 1];
    if (key === "ArrowRight") return cells[at + 1];
    if (key === "ArrowUp") return cells.slice(0, at).reverse().find(inColumn);
    if (key === "ArrowDown") return cells.slice(at + 1).find(inColumn);
    return key === "Home" ? cells[0] : cells[cells.length - 1];
  };
  nextOf(event.key)?.focus();
}

/** Picks an emoji, or null for the “#”. */
export function EmojiPicker({
  value,
  onPick,
}: {
  value: string | null;
  onPick: (emoji: string | null) => void;
}) {
  const [text, setText] = React.useState("");
  const { data: groups } = useQuery({
    queryKey: ["emoji"],
    queryFn: async () =>
      (await import("@/lib/design/emoji.json"))
        .default as unknown as EmojiGroup[],
    staleTime: Number.POSITIVE_INFINITY,
  });
  const typed = readEmoji(text);
  const found = React.useMemo(
    (): EmojiItem[] =>
      typed ? [[typed, "This emoji", ""]] : searchEmoji(groups ?? [], text),
    [groups, text, typed],
  );
  const isSearching = text.trim() !== "";
  const shown: EmojiGroup[] = isSearching
    ? [["Results", found]]
    : (groups ?? []);
  // One stop for Tab: the picked emoji, or else the first.
  const stop =
    shown.flatMap(([, items]) => items).find(([emoji]) => emoji === value) ??
    shown[0]?.[1][0];

  return (
    <div className="grid gap-2">
      <div className="flex items-center gap-2">
        <Input
          type="search"
          value={text}
          onChange={(e) => setText(e.target.value)}
          onKeyDown={(e) => {
            if (e.key !== "Enter") return;
            // Not the form around it.
            e.preventDefault();
            if (found[0]) onPick(found[0][0]);
          }}
          placeholder="Search, or paste an emoji"
          aria-label="Search emoji"
          // The keyboard of a phone would cover the emoji.
          autoFocus={!window.matchMedia("(pointer: coarse)").matches}
          boxClassName="flex-1"
        />
        <button
          type="button"
          aria-pressed={value === null}
          onClick={() => onPick(null)}
          className={cn(
            cellClass,
            "h-9.5 w-auto shrink-0 grid-flow-col gap-1.5 px-3 text-control [&>svg]:size-3.75",
          )}
        >
          <Hash aria-hidden />
          No emoji
        </button>
      </div>
      <div
        onKeyDown={moveInGrid}
        className="h-[min(320px,45dvh)] overflow-y-auto overscroll-contain"
      >
        {shown.map(
          ([name, items]) =>
            items.length > 0 && (
              <section key={name} aria-label={name}>
                <h3 className={headingClass}>{name}</h3>
                <div className={gridClass}>
                  {items.map((item) => (
                    <button
                      key={item[0]}
                      type="button"
                      data-emoji
                      tabIndex={item === stop ? 0 : -1}
                      aria-label={item[1]}
                      aria-pressed={item[0] === value}
                      title={item[1]}
                      onClick={() => onPick(item[0])}
                      className={cn(cellClass, "emoji")}
                    >
                      {item[0]}
                    </button>
                  ))}
                </div>
              </section>
            ),
        )}
        {isSearching && groups && !found.length && (
          <p className="m-0 py-6 text-center text-control text-muted-foreground">
            No emoji found
          </p>
        )}
      </div>
    </div>
  );
}
