"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { toast } from "@/components/ui/toast";
import {
  type LookPick,
  type LookPicks,
  usePreferencesStore,
} from "@/features/preferences";
import {
  type LookChanges,
  type LookDefaults,
  lookDefaultsQuery,
  saveLookDefaults,
} from "./api";
import { USUAL_FONT } from "./fonts";
import { BLUE } from "./theme-css";

/** A pick counts until the account gets another default. */
const isCurrent = (pick: LookPick | null, revision: number) =>
  !!pick && pick.revision === revision;

export function resolveLook(defaults: LookDefaults, picks: LookPicks) {
  const defaultColor = defaults.themeColor ?? BLUE;
  const defaultFont = defaults.font ?? USUAL_FONT;
  return {
    defaultColor,
    defaultFont,
    color: isCurrent(picks.color, defaults.themeRevision)
      ? (picks.color?.value ?? defaultColor)
      : defaultColor,
    font: isCurrent(picks.font, defaults.fontRevision)
      ? (picks.font?.value ?? defaultFont)
      : defaultFont,
  };
}

/** The colors and font of this browser; undefined until the account's are here. */
export function useLook() {
  const { data } = useQuery(lookDefaultsQuery);
  const picks = usePreferencesStore((s) => s.look);
  const setPick = usePreferencesStore((s) => s.setLookPick);
  if (!data) return undefined;
  return {
    ...resolveLook(data, picks),
    pickColor: (value: string) =>
      setPick("color", { value, revision: data.themeRevision }),
    pickFont: (value: string) =>
      setPick("font", { value, revision: data.fontRevision }),
  };
}

/** Saves a default for every device, with an undo that also brings back their own picks. */
export function useSaveDefault() {
  const queryClient = useQueryClient();
  const save = async (changes: LookChanges) => {
    await queryClient.cancelQueries(lookDefaultsQuery);
    queryClient.setQueryData(
      lookDefaultsQuery.queryKey,
      await saveLookDefaults(changes),
    );
  };
  return useMutation({
    mutationFn: async (input: { changes: LookChanges; done: string }) => {
      const before = await queryClient.fetchQuery(lookDefaultsQuery);
      await save(input.changes);
      return before;
    },
    onSuccess: (before, { changes, done }) => {
      const undo: LookChanges =
        changes.font !== undefined
          ? { font: before.font, fontRevision: before.fontRevision }
          : {
              themeColor: before.themeColor,
              themeRevision: before.themeRevision,
            };
      toast.success(done, {
        undo: () => save(undo).catch(() => toast.error("Couldn’t undo that")),
      });
    },
    onError: () => toast.error("Couldn’t save the default"),
  });
}
