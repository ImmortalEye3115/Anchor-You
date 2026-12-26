import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import {
  askForPassword,
  askToUnlock,
  STAYS_UNLOCKED,
  useHiddenNotesStore,
} from "./store";

const store = () => useHiddenNotesStore.getState();

describe("hidden notes", () => {
  beforeEach(() => {
    vi.useFakeTimers();
    store().settle(false);
    store().lockAll();
  });

  afterEach(() => vi.useRealTimers());

  it("stays unlocked for ten minutes after the last use", () => {
    store().unlock("n1");
    vi.advanceTimersByTime(STAYS_UNLOCKED - 1000);
    store().unlock("n1");
    vi.advanceTimersByTime(STAYS_UNLOCKED - 1000);
    expect(store().unlocked.has("n1")).toBe(true);
    vi.advanceTimersByTime(1000);
    expect(store().unlocked.has("n1")).toBe(false);
  });

  it("opens only the note that was asked for", async () => {
    const asked = askToUnlock("n1");
    store().settle(true);
    expect(await asked).toBe(true);
    expect([...store().unlocked]).toEqual(["n1"]);
    store().lock("n1");
    expect(store().unlocked.size).toBe(0);
  });

  it("opens nothing when the dialog is closed", async () => {
    const asked = askToUnlock("n1");
    store().settle(false);
    expect(await asked).toBe(false);
    expect(store().unlocked.size).toBe(0);
  });

  it("a second question ends the first", async () => {
    const first = askForPassword();
    const second = askForPassword();
    store().settle(true);
    expect(await first).toBe(false);
    expect(await second).toBe(true);
  });
});
