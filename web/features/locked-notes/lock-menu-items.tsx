"use client";

import { Lock, LockOpen } from "lucide-react";
import * as React from "react";
import {
  DropdownMenuItem,
  DropdownMenuSwitchItem,
} from "@/components/ui/dropdown-menu";
import type { LockOptions } from "./api";
import { useLockDefaults } from "./use-lock-defaults";

/** Lock; for a locked note, Remove lock and whether its title shows. */
export function LockMenuItems({
  lock,
  onLock,
  onRemoveLock,
}: {
  /** The locked note's choices; null when it isn't locked. */
  lock: LockOptions | null;
  /** Locks the note, or changes the choices of a locked one. */
  onLock: (options: LockOptions) => void;
  onRemoveLock: () => void;
}) {
  const defaults = useLockDefaults();
  // Moves the switch before the server has answered.
  const [picked, setPicked] = React.useState<boolean | null>(null);
  if (!lock) {
    return (
      <DropdownMenuItem onSelect={() => onLock(defaults)}>
        <Lock />
        Lock
      </DropdownMenuItem>
    );
  }
  return (
    <>
      <DropdownMenuItem onSelect={onRemoveLock}>
        <LockOpen />
        Remove lock
      </DropdownMenuItem>
      <DropdownMenuSwitchItem
        className="ml-9 min-h-7.5 py-1 pl-2 text-muted-foreground text-xs data-highlighted:text-foreground"
        checked={picked ?? lock.showTitle}
        onCheckedChange={(showTitle) => {
          setPicked(showTitle);
          onLock({ showTitle });
        }}
      >
        {/* Runs down from the padlock to here. */}
        <span
          aria-hidden
          className="pointer-events-none absolute top-0 -left-4.75 h-4 w-4.5 rounded-bl-md border-muted-foreground/60 border-b-[1.5px] border-l-[1.5px]"
        />
        Show title
      </DropdownMenuSwitchItem>
    </>
  );
}
