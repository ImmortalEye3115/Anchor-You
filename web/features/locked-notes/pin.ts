import { queryOptions } from "@tanstack/react-query";
import { HTTPError } from "ky";
import { useAuthStore } from "@/features/auth/store";
import { api } from "@/lib/api/client";

export interface PinStatus {
  isSet: boolean;
  /** Asked for in place of the password. */
  isFallback: boolean;
  /** Locking a first note has said that there can be a PIN. */
  wasOffered: boolean;
  /** What to give before the PIN is set anew. */
  proof: "password" | "pin" | "signIn" | null;
}

export type PinProof = { password: string } | { currentPin: string } | null;

export const pinQuery = queryOptions({
  queryKey: ["notes-pin"],
  queryFn: () => api.get("api/notes-pin").json<PinStatus>(),
});

export const setPin = (pin: string, proof: PinProof): Promise<PinStatus> =>
  api.put("api/notes-pin", { json: { pin, ...proof } }).json();

export const removePin = (proof: PinProof): Promise<PinStatus> =>
  api.post("api/notes-pin/remove", { json: { ...proof } }).json();

export const updatePin = (
  changes: Partial<Pick<PinStatus, "isFallback" | "wasOffered">>,
): Promise<PinStatus> => api.patch("api/notes-pin", { json: changes }).json();

export async function verifyPin(pin: string, noteId?: string): Promise<string> {
  const { unlockToken } = await api
    .post("api/notes-pin/verify", { json: { pin, noteId } })
    .json<{ unlockToken: string }>();
  return unlockToken;
}

export const hasPassword = () =>
  useAuthStore.getState().user?.hasPassword !== false;

export type Way = "password" | "pin" | "none";

/**
 * What to ask a person for. A browser has no system lock, so it is always the
 * fallback; an account without a password only has the PIN.
 */
export function wayIn(
  pin: Pick<PinStatus, "isSet" | "isFallback">,
  withPassword: boolean,
  isForNotes: boolean,
): Way {
  if (!withPassword) return pin.isSet ? "pin" : "none";
  return isForNotes && pin.isSet && pin.isFallback ? "pin" : "password";
}

export const MOST_DIGITS = 12;
export const FEWEST_DIGITS = 4;

export const onlyDigits = (typed: string) =>
  typed.replace(/\D/g, "").slice(0, MOST_DIGITS);

/** Seconds until another try, when there were too many wrong ones. */
export function waitOf(error: unknown): number | null {
  if (!(error instanceof HTTPError) || error.response.status !== 429)
    return null;
  const { retryAfter } = (error.data ?? {}) as { retryAfter?: number };
  return retryAfter ?? 30;
}

export const statusOf = (error: unknown) =>
  error instanceof HTTPError ? error.response.status : 0;
