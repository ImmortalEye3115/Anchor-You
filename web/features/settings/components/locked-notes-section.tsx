"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { LoadFailedRow } from "@/components/ui/empty-state";
import { SegmentedControl } from "@/components/ui/segmented-control";
import { Switch } from "@/components/ui/switch";
import {
  checkIdleTime,
  type LockOptions,
  lockDefaultsQuery,
  saveLockDefaults,
} from "@/features/locked-notes";
import { type LockAfter, usePreferencesStore } from "@/features/preferences";
import {
  Row,
  RowText,
  SaveStatus,
  Section,
  useSaveStatus,
} from "./settings-blocks";

const LOCK_AFTER_OPTIONS = [
  { value: "1", label: "1 min" },
  { value: "5", label: "5 min" },
  { value: "10", label: "10 min" },
  { value: "30", label: "30 min" },
] as const;

export function LockedNotesSection() {
  const queryClient = useQueryClient();
  const defaults = useQuery(lockDefaultsQuery);
  const { locks, setLockAfter } = usePreferencesStore();
  const [titleStatus, setTitleStatus] = useSaveStatus();
  const [searchStatus, setSearchStatus] = useSaveStatus();

  const save = useMutation({
    mutationFn: saveLockDefaults,
    onMutate: (options) => {
      const before = queryClient.getQueryData(lockDefaultsQuery.queryKey);
      queryClient.setQueryData(lockDefaultsQuery.queryKey, options);
      return before;
    },
    onError: (_, __, before) =>
      queryClient.setQueryData(lockDefaultsQuery.queryKey, before),
  });

  const change = (
    changes: Partial<LockOptions>,
    setStatus: typeof setTitleStatus,
  ) => {
    if (!defaults.data) return;
    setStatus("saving");
    save.mutate(
      { ...defaults.data, ...changes },
      {
        onSuccess: () => setStatus("saved"),
        onError: () => setStatus("failed"),
      },
    );
  };

  return (
    <Section
      id="locked-notes"
      title="Locked notes"
      description="What notes start with when you lock them. Change one note’s choices from its menu."
    >
      {defaults.isError && !defaults.data ? (
        <Row>
          <LoadFailedRow
            className="flex-1"
            message="Couldn’t load your choices."
            onRetry={() => defaults.refetch()}
            isRetrying={defaults.isFetching}
          />
        </Row>
      ) : (
        <>
          <Row>
            <RowText
              title={<label htmlFor="lock-show-title">Show title</label>}
              text="The title stays readable. The rest of the note is frosted."
              saved={<SaveStatus state={titleStatus} />}
            />
            <Switch
              id="lock-show-title"
              disabled={!defaults.data}
              checked={!!defaults.data?.showTitle}
              onCheckedChange={(showTitle) =>
                change({ showTitle }, setTitleStatus)
              }
            />
          </Row>
          <Row>
            <RowText
              title={
                <label htmlFor="lock-hide-from-search">Hide from search</label>
              }
              text="When off, a search finds a locked note by its title, never by its text."
              saved={<SaveStatus state={searchStatus} />}
            />
            <Switch
              id="lock-hide-from-search"
              disabled={!defaults.data}
              checked={!defaults.data?.isSearchable}
              onCheckedChange={(isHidden) =>
                change({ isSearchable: !isHidden }, setSearchStatus)
              }
            />
          </Row>
        </>
      )}
      <Row>
        <RowText
          title="Lock after"
          text="How long unlocked notes stay open in this browser when you’re not using Anchor."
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
    </Section>
  );
}
