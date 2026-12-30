"use client";

import { SegmentedControl } from "@/components/ui/segmented-control";
import { checkIdleTime } from "@/features/locked-notes";
import { type LockAfter, usePreferencesStore } from "@/features/preferences";
import { NotesPinRows } from "./notes-pin-rows";
import { Row, RowText, Section } from "./settings-blocks";

const LOCK_AFTER_OPTIONS = [
  { value: "1", label: "1 min" },
  { value: "5", label: "5 min" },
  { value: "10", label: "10 min" },
  { value: "30", label: "30 min" },
] as const;

export function LockedNotesSection() {
  const { locks, setLockAfter } = usePreferencesStore();

  return (
    <Section
      id="locked-notes"
      title="Locked notes"
      description="Hide the contents of notes behind a security check."
    >
      <Row>
        <RowText
          title="Lock after"
          text="Automatically relock notes after a period of inactivity."
        />
        <SegmentedControl
          aria-label="Lock after"
          value={String(locks.lockAfter) as `${LockAfter}`}
          options={LOCK_AFTER_OPTIONS}
          onValueChange={(minutes) => {
            setLockAfter(Number(minutes) as LockAfter);
            checkIdleTime();
          }}
        />
      </Row>
      <NotesPinRows />
    </Section>
  );
}
