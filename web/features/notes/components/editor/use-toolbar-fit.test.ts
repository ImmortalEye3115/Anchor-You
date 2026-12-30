import { describe, expect, it } from "vitest";
import { countThatFit, gridFor } from "./use-toolbar-fit";

/** "bb|b": buttons of 10 and dividers of 2. */
const items = (text: string) =>
  [...text].map((c) => ({ width: c === "|" ? 2 : 10, isDivider: c === "|" }));

describe("fitting a toolbar", () => {
  it("counts what fits and leaves no divider at the end", () => {
    expect(countThatFit(items("bb|bb"), 100)).toBe(5);
    expect(countThatFit(items("bb|bb"), 50)).toBe(5);
    expect(countThatFit(items("bb|bb"), 49)).toBe(4);
    expect(countThatFit(items("bb|bb"), 30)).toBe(2);
    expect(countThatFit(items("bb|bb"), 5)).toBe(0);
  });

  it("evens out the rows", () => {
    expect(gridFor(19, 8, () => 2)).toEqual({ rows: 3, columns: 7 });
    expect(gridFor(18, 16, () => 2)).toEqual({ rows: 2, columns: 10 });
    expect(gridFor(4, 8, () => 2)).toEqual({ rows: 1, columns: 6 });
  });
});
