"use client";

import { useQuery } from "@tanstack/react-query";
import { useMemo } from "react";
import { getTags } from "./api";
import type { Tag, TagLabel } from "./types";
import { isHiddenTag } from "./utils";

const NO_TAGS: TagLabel[] = [];

// Without counts, archiving or trashing a note doesn't redraw every card.
const toLabels = (tags: Tag[]): TagLabel[] =>
  listedTags(tags).map(({ id, name, color }) => ({ id, name, color }));

function listedTags(tags: Tag[]): Tag[] {
  return tags.filter((tag) => !isHiddenTag(tag));
}

const hiddenIds = (tags: Tag[]): string[] =>
  tags.filter(isHiddenTag).map((tag) => tag.id);

export function useTags() {
  return useQuery({
    queryKey: ["tags"],
    queryFn: getTags,
    select: listedTags,
  });
}

/**
 * Tells whether a note is hidden; undefined until the tags are here. If they
 * can't be read, any note with a tag might be, so it counts as hidden.
 */
export function useIsHidden():
  | ((note: { tagIds?: string[] }) => boolean)
  | undefined {
  const { data, isError } = useQuery({
    queryKey: ["tags"],
    queryFn: getTags,
    select: hiddenIds,
  });
  return useMemo(() => {
    if (data) return (note) => !!note.tagIds?.some((id) => data.includes(id));
    return isError ? (note) => !!note.tagIds?.length : undefined;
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
