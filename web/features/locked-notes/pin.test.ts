import { describe, expect, it } from "vitest";
import { onlyDigits, wayIn } from "./pin";

const pin = (isSet: boolean, isFallback = isSet) => ({ isSet, isFallback });

describe("what a person is asked for", () => {
  it("is the PIN for notes, while the switch is on", () => {
    expect(wayIn(pin(true), true, true)).toBe("pin");
    expect(wayIn(pin(true, false), true, true)).toBe("password");
    expect(wayIn(pin(false), true, true)).toBe("password");
  });

  it("is the password for the rest of the account", () => {
    expect(wayIn(pin(true), true, false)).toBe("password");
  });

  it("is always the PIN without a password", () => {
    expect(wayIn(pin(true, false), false, true)).toBe("pin");
    expect(wayIn(pin(true), false, false)).toBe("pin");
    expect(wayIn(pin(false), false, true)).toBe("none");
  });

  it("takes digits only", () => {
    expect(onlyDigits("12 3a4")).toBe("1234");
    expect(onlyDigits("12345678901234")).toHaveLength(12);
  });
});
