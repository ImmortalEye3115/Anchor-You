import { MoreChip, TagChip } from "@/features/tags/components/tag-chip";
import type { TagLabel } from "@/features/tags/types";
import { sortTagsByName } from "@/features/tags/utils";

/** The first tags of a note, at the foot of its card. */
export function CardTags({
  tagIds = [],
  tagMap,
}: {
  tagIds?: string[];
  tagMap: Map<string, TagLabel>;
}) {
  const tags = sortTagsByName(tagIds.flatMap((id) => tagMap.get(id) ?? []));
  if (!tags.length) return null;
  return (
    <div className="nc-tags">
      {tags.slice(0, 3).map((t) => (
        <TagChip
          key={t.id}
          name={t.name}
          color={t.color}
          emoji={t.emoji}
          size="sm"
        />
      ))}
      {tags.length > 3 && <MoreChip count={tags.length - 3} />}
    </div>
  );
}
