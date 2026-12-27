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

/** The fewest rows for `cells`, then the fewest columns that keep to them. */
export function gridFor(cells: number, most: number) {
  const rows = Math.ceil(cells / Math.max(1, most));
  return { rows, columns: Math.ceil(cells / rows) };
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
    let lastWidth = -1;
    const arrange = () => {
      if (el.clientWidth === lastWidth) return;
      lastWidth = el.clientWidth;
      const children = [...tools.children] as HTMLElement[];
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
      if (isAll) return;
      if (isExpanded) {
        const buttons = items.filter(({ isDivider }) => !isDivider);
        const widest = Math.max(...buttons.map(({ width }) => width));
        const { rows, columns } = gridFor(
          // The end takes the place of two.
          buttons.length + 2,
          Math.floor((room + GAP) / (widest + GAP)),
        );
        el.style.setProperty("--tb-rows", String(rows));
        el.style.setProperty("--tb-columns", String(columns));
        return;
      }
      const count = countThatFit(items, room - endWidth - GAP);
      children.forEach((child, i) => {
        child.hidden = i >= count;
      });
    };
    arrange();
    const observer = new ResizeObserver(arrange);
    observer.observe(el);
    return () => observer.disconnect();
  }, [bar, isExpanded, contents]);

  return isTight;
}
