"use client";

import { useQuery } from "@tanstack/react-query";
import { useMemo } from "react";
import { getTags } from "./api";
import type { Tag, TagLabel } from "./types";
import { isLockTag, LOCK_TAG_NAMES } from "./utils";

const NO_TAGS: TagLabel[] = [];

// Without counts, archiving or trashing a note doesn't redraw every card.
const toLabels = (tags: Tag[]): TagLabel[] =>
  listedTags(tags).map(({ id, name, color, emoji }) => ({
    id,
    name,
    color,
    emoji,
  }));

function listedTags(tags: Tag[]): Tag[] {
  return tags.filter((tag) => !isLockTag(tag));
}

type LockTagIds = Record<"lock" | "showTitle", string | undefined>;

const lockTagIds = (tags: Tag[]): LockTagIds => {
  const idOf = (name: string) => tags.find((tag) => tag.name === name)?.id;
  return {
    lock: idOf(LOCK_TAG_NAMES.lock),
    showTitle: idOf(LOCK_TAG_NAMES.showTitle),
  };
};

export function useTags() {
  return useQuery({
    queryKey: ["tags"],
    queryFn: getTags,
    select: listedTags,
  });
}

type Tagged = { tagIds?: string[] };

export interface LockReader {
  isLocked: (note: Tagged) => boolean;
  showsTitle: (note: Tagged) => boolean;
}

/**
 * Tells how notes are locked; undefined until the tags are here. If they can't
 * be read, any note with a tag might be, so it counts as locked.
 */
export function useLockReader(): LockReader | undefined {
  const { data, isError } = useQuery({
    queryKey: ["tags"],
    queryFn: getTags,
    select: lockTagIds,
  });
  return useMemo(() => {
    if (!data) {
      if (!isError) return undefined;
      return {
        isLocked: (note) => !!note.tagIds?.length,
        showsTitle: () => false,
      };
    }
    const has = (id: string | undefined) => (note: Tagged) =>
      !!id && !!note.tagIds?.includes(id);
    return {
      isLocked: has(data.lock),
      showsTitle: has(data.showTitle),
    };
  }, [data, isError]);
}

export function useTagMap(): Map<string, TagLabel> {
  const { data: tags = NO_TAGS } = useQuery({
    queryKey: ["tags"],
    queryFn: getTags,
    select: toLabels,
  });
  return useMemo(() => new Map(tags.map((t) => [t.id, t])), [tags]);
}
