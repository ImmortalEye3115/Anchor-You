import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { usePreferencesStore } from "@/features/preferences";
import { addUnlockTokens } from "@/lib/api/unlock-tokens";
import {
  askForPassword,
  askToUnlock,
  noteUse,
  secondsLeft,
  useLocksStore,
  WARNING_TIME,
} from "./store";

const store = () => useLocksStore.getState();
const IDLE = 10 * 60 * 1000;

const question = { title: "", description: "", confirmLabel: "" };

const sentTokens = (method: string, url: string) => {
  const headers = new Headers();
  addUnlockTokens(headers, method, url);
  return headers.get("X-Anchor-Unlock");
};

describe("locked notes", () => {
  beforeEach(() => {
    vi.useFakeTimers();
    store().settle(null);
    store().relockAll();
    usePreferencesStore.getState().setLockAfter(10);
  });

  afterEach(() => vi.useRealTimers());

  it("locks everything after ten minutes without use", () => {
    store().unlock("n1", "t1");
    store().unlock("n2", "t2");
    vi.advanceTimersByTime(IDLE - 1000);
    noteUse();
    vi.advanceTimersByTime(IDLE - 1000);
    expect(store().unlocked.size).toBe(2);
    vi.advanceTimersByTime(1000);
    expect(store().unlocked.size).toBe(0);
  });

  it("warns a minute before, until someone uses the app", () => {
    store().unlock("n1", "t1");
    vi.advanceTimersByTime(IDLE - WARNING_TIME - 1);
    expect(store().isLockingSoon).toBe(false);
    vi.advanceTimersByTime(1);
    expect(store().isLockingSoon).toBe(true);
    noteUse();
    expect(store().isLockingSoon).toBe(false);
    vi.advanceTimersByTime(IDLE - WARNING_TIME);
    expect(store().isLockingSoon).toBe(true);
  });

  it("locks on the first use after a computer slept through it", () => {
    store().unlock("n1", "t1");
    vi.setSystemTime(Date.now() + IDLE);
    noteUse();
    expect(store().unlocked.size).toBe(0);
  });

  it("waits as long as this browser was told to", () => {
    usePreferencesStore.getState().setLockAfter(1);
    store().unlock("n1", "t1");
    vi.advanceTimersByTime(60 * 1000);
    expect(store().unlocked.size).toBe(0);
  });

  it("counts down, for less time when the wait is short", () => {
    store().unlock("n1", "t1");
    vi.advanceTimersByTime(IDLE - 45 * 1000);
    expect(secondsLeft()).toBe(45);
    store().relockAll();
    usePreferencesStore.getState().setLockAfter(1);
    store().unlock("n1", "t1");
    vi.advanceTimersByTime(29 * 1000);
    expect(store().isLockingSoon).toBe(false);
    vi.advanceTimersByTime(1000);
    expect(store().isLockingSoon).toBe(true);
    expect(secondsLeft()).toBe(30);
  });

  it("opens only the note that was asked for", async () => {
    const asked = askToUnlock("n1");
    expect(store().question?.noteId).toBe("n1");
    store().settle("t1");
    expect(await asked).toBe(true);
    expect([...store().unlocked]).toEqual(["n1"]);
    store().relock("n1");
    expect(store().unlocked.size).toBe(0);
  });

  it("reads with the token only while unlocked, but still saves", () => {
    store().unlock("n1", "t1");
    expect(sentTokens("GET", "/api/notes/n1")).toBe("t1");
    store().relock("n1");
    expect(sentTokens("GET", "/api/notes/n1")).toBeNull();
    expect(sentTokens("PATCH", "/api/notes/n1")).toBe("t1");
  });

  it("opens nothing when the dialog is closed", async () => {
    const asked = askToUnlock("n1");
    store().settle(null);
    expect(await asked).toBe(false);
    expect(store().unlocked.size).toBe(0);
  });

  it("a second question ends the first", async () => {
    const first = askForPassword(question);
    const second = askForPassword(question);
    store().settle("t1");
    expect(await first).toBeNull();
    expect(await second).toBe("t1");
  });
});
