"use client";

import { LockOpen } from "lucide-react";
import { TopBarButton } from "@/components/layout/app-page";
import { toast } from "@/components/ui/toast";
import { Tip } from "@/components/ui/tooltip";
import { plural } from "@/lib/utils";
import { useLocksStore } from "./store";

/** Locks every note that is unlocked; there only while one is. */
export function RelockButton() {
  const count = useLocksStore((s) => s.unlocked.size);
  const relockAll = useLocksStore((s) => s.relockAll);
  if (!count) return null;
  return (
    <Tip label={`Lock ${plural(count, "unlocked note")} again`}>
      <TopBarButton
        icon={<LockOpen aria-hidden />}
        onClick={() => {
          relockAll();
          toast.success(`${plural(count, "note")} relocked`);
        }}
      >
        Relock {count}
      </TopBarButton>
    </Tip>
  );
}
