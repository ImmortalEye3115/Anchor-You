import { type RefObject, useLayoutEffect, useState } from "react";

const GAP = 2;

/** How many leading items fit; without all of them, none ends on a divider. */
export function countThatFit(
  items: { width: number; isDivider: boolean }[],
  room: number,
): number {
  let used = 0;
  let count = 0;
  for (const { width } of items) {
    const next = used + width + (count ? GAP : 0);
    if (next > room) break;
    used = next;
    count++;
  }
  if (count === items.length) return count;
  while (count && items[count - 1].isDivider) count--;
  return count;
}

/**
 * The fewest rows for `buttons` and the end, then the fewest columns that keep
 * to them. `endCells` tells how many of a row's columns the end takes.
 */
export function gridFor(
  buttons: number,
  most: number,
  endCells: (columns: number) => number,
) {
  let columns = Math.max(1, most);
  const rowsWith = (count: number) =>
    Math.ceil((buttons + endCells(count)) / count);
  const rows = rowsWith(columns);
  while (columns > 1 && rowsWith(columns - 1) === rows) columns--;
  return { rows, columns };
}

/**
 * Keeps a toolbar on one row by hiding what doesn't fit, or lays it out as a
 * grid when it is opened up. Answers whether anything didn't fit.
 *
 * Inside the bar, `.tb-tools` holds the tools and `.tb-end` what always shows.
 */
export function useToolbarFit(
  bar: RefObject<HTMLElement | null>,
  isExpanded: boolean,
  /** Changes when the tools or the end do. */
  contents: string,
): boolean {
  const [isTight, setIsTight] = useState(false);

  // biome-ignore lint/correctness/useExhaustiveDependencies: measures again when the contents change
  useLayoutEffect(() => {
    const el = bar.current;
    const tools = el?.querySelector<HTMLElement>(".tb-tools");
    const end = el?.querySelector<HTMLElement>(".tb-end");
    if (!el || !tools || !end) return;
    const children = [...tools.children] as HTMLElement[];
    // The buttons grow on phones, and not always together with the bar.
    const sizes = () =>
      [el.clientWidth, end.offsetWidth, children[0]?.offsetWidth].join();
    let lastSizes = "";
    const arrange = () => {
      if (sizes() === lastSizes) return;
      for (const child of children) child.hidden = false;
      // Their own widths, as one row would have them.
      el.dataset.measuring = "";
      const items = children.map((child) => {
        const { marginLeft, marginRight } = getComputedStyle(child);
        return {
          width:
            child.offsetWidth +
            Number.parseFloat(marginLeft) +
            Number.parseFloat(marginRight),
          isDivider: child.classList.contains("dv"),
        };
      });
      const more = end.querySelector<HTMLElement>(".tb-more");
      const moreWidth = more?.offsetWidth ?? 0;
      const endWidth = end.offsetWidth;
      delete el.dataset.measuring;

      const style = getComputedStyle(el);
      const room =
        el.clientWidth -
        Number.parseFloat(style.paddingLeft) -
        Number.parseFloat(style.paddingRight);
      const isAll =
        countThatFit(items, room - (endWidth - moreWidth) - GAP) ===
        items.length;
      setIsTight(!isAll);
      lastSizes = sizes();
      if (isAll) return;
      if (isExpanded) {
        const buttons = items.filter(({ isDivider }) => !isDivider);
        const widest = Math.max(...buttons.map(({ width }) => width));
        const most = Math.floor((room + GAP) / (widest + GAP));
        const { rows, columns } = gridFor(buttons.length, most, (count) =>
          // Of the row, whose cells are wider than the buttons.
          Math.ceil((endWidth + GAP) / ((room + GAP) / count)),
        );
        el.style.setProperty("--tb-rows", String(rows));
        el.style.setProperty("--tb-columns", String(columns));
        el.style.setProperty(
          "--tb-end",
          String(Math.ceil((endWidth + GAP) / ((room + GAP) / columns))),
        );
        return;
      }
      const count = countThatFit(items, room - endWidth - GAP);
      children.forEach((child, i) => {
        child.hidden = i >= count;
      });
    };
    arrange();
    const observer = new ResizeObserver(arrange);
    for (const part of [el, end, children[0]]) if (part) observer.observe(part);
    return () => observer.disconnect();
  }, [bar, isExpanded, contents]);

  return isTight;
}
