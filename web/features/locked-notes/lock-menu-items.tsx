"use client";

import { Lock, LockOpen } from "lucide-react";
import { DropdownMenuItem } from "@/components/ui/dropdown-menu";

/** Lock, or Remove lock for a locked note. */
export function LockMenuItems({
  isLocked,
  onLock,
  onRemoveLock,
}: {
  isLocked: boolean;
  onLock: () => void;
  onRemoveLock: () => void;
}) {
  return isLocked ? (
    <DropdownMenuItem onSelect={onRemoveLock}>
      <LockOpen />
      Remove lock
    </DropdownMenuItem>
  ) : (
    <DropdownMenuItem onSelect={onLock}>
      <Lock />
      Lock
    </DropdownMenuItem>
  );
}
