import { describe, expect, it } from "vitest";
import { peaksOf } from "./audio-shape";

describe("the shape of a sound", () => {
  it("scales the loudest part to 1 and leaves silence flat", () => {
    expect(peaksOf(Float32Array.of(0.1, -0.2, 0.4, 0), 2)).toEqual([
      expect.closeTo(0.5),
      1,
    ]);
    expect(peaksOf(new Float32Array(8), 2)).toEqual([0, 0]);
  });
});
