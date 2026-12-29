import type { QueryClient } from "@tanstack/react-query";
import { toast } from "@/components/ui/toast";
import { hasPassword, pinQuery, updatePin } from "./pin";

export const PIN_SETTINGS = "/settings#set-locked-notes";
export const NEEDS_PIN = "Set a PIN in Settings to use locked notes";

/** False, and says why, when nothing could open a locked note in a browser. */
export async function canLockNotes(
  queryClient: QueryClient,
  openSettings: () => void,
): Promise<boolean> {
  if (hasPassword()) return true;
  const { isSet } = await queryClient.fetchQuery(pinQuery);
  if (!isSet)
    toast.error(NEEDS_PIN, {
      action: { label: "Settings", onClick: openSettings },
    });
  return isSet;
}

/** Says once, after a first note was locked, that there can be a PIN. */
export async function offerPin(
  queryClient: QueryClient,
  openSettings: () => void,
): Promise<void> {
  try {
    const { isSet, wasOffered } = await queryClient.fetchQuery(pinQuery);
    if (isSet || wasOffered) return;
    toast.info("Set up a PIN for your locked notes in Settings", {
      action: { label: "Settings", onClick: openSettings },
    });
    queryClient.setQueryData(
      pinQuery.queryKey,
      await updatePin({ wasOffered: true }),
    );
  } catch {
    // It comes with the next lock.
  }
}
