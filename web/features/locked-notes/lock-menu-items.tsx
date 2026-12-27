"use client";

import { ArrowLeft, ChevronRight, Lock, LockOpen } from "lucide-react";
import * as React from "react";
import {
  DropdownMenuItem,
  DropdownMenuSeparator,
  DropdownMenuSwitchItem,
} from "@/components/ui/dropdown-menu";
import type { LockOptions } from "./api";
import { useLockDefaults } from "./use-lock-defaults";

interface LockMenuProps {
  /** The locked note's choices; null when it isn't locked. */
  lock: LockOptions | null;
  /** Locks the note, or changes the choices of a locked one. */
  onLock: (options: LockOptions) => void;
}

/** Lock or Remove lock, and a chevron to the choices for it. */
export function LockMenuItems({
  lock,
  onLock,
  onRemoveLock,
  onShowOptions,
}: LockMenuProps & { onRemoveLock: () => void; onShowOptions: () => void }) {
  const defaults = useLockDefaults();
  return (
    <div className="flex">
      <DropdownMenuItem
        className="flex-1"
        onSelect={() => (lock ? onRemoveLock() : onLock(defaults))}
      >
        {lock ? <LockOpen /> : <Lock />}
        {lock ? "Remove lock" : "Lock"}
      </DropdownMenuItem>
      <DropdownMenuItem
        aria-label="Lock options"
        className="w-9 flex-none justify-center px-0"
        onSelect={(e) => {
          e.preventDefault();
          onShowOptions();
        }}
      >
        <ChevronRight />
      </DropdownMenuItem>
    </div>
  );
}

/** Takes the menu's place while the choices are open. */
export function LockOptionsMenu({
  lock,
  onLock,
  onBack,
}: LockMenuProps & { onBack: () => void }) {
  const defaults = useLockDefaults();
  const [picked, setPicked] = React.useState<LockOptions | null>(null);
  const backRef = React.useRef<HTMLDivElement>(null);
  const options = picked ?? lock ?? defaults;
  const change = (changes: Partial<LockOptions>) => {
    const next = { ...options, ...changes };
    setPicked(next);
    if (lock) onLock(next);
  };
  // The item that had focus is gone with the menu this replaced.
  React.useEffect(() => backRef.current?.focus({ preventScroll: true }), []);
  return (
    <>
      <DropdownMenuItem
        ref={backRef}
        className="font-medium"
        onSelect={(e) => {
          e.preventDefault();
          onBack();
        }}
      >
        <ArrowLeft />
        Lock options
      </DropdownMenuItem>
      <DropdownMenuSeparator />
      <DropdownMenuSwitchItem
        checked={options.showTitle}
        onCheckedChange={(showTitle) => change({ showTitle })}
      >
        Show title
      </DropdownMenuSwitchItem>
      <DropdownMenuSwitchItem
        checked={!options.isSearchable}
        onCheckedChange={(isHidden) => change({ isSearchable: !isHidden })}
      >
        Hide from search
      </DropdownMenuSwitchItem>
      {!lock && (
        <>
          <DropdownMenuSeparator />
          <DropdownMenuItem onSelect={() => onLock(options)}>
            <Lock />
            Lock note
          </DropdownMenuItem>
        </>
      )}
    </>
  );
}
