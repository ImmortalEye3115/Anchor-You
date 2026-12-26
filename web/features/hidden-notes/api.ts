import { bulkAddTagsToNotes, getNote, saveNote } from "@/features/notes/api";
import { createTag, getTags } from "@/features/tags/api";
import { HIDDEN_TAG_NAME, isHiddenTag } from "@/features/tags/utils";
import { eachLimited } from "@/lib/each";

export async function hideNotes(noteIds: string[]): Promise<void> {
  const tag =
    (await getTags()).find(isHiddenTag) ??
    (await createTag({ name: HIDDEN_TAG_NAME, color: "#90A4AE" }));
  await bulkAddTagsToNotes(noteIds, [tag.id]);
}

export async function unhideNotes(noteIds: string[]): Promise<void> {
  const hidden = new Set(
    (await getTags()).filter(isHiddenTag).map((tag) => tag.id),
  );
  await eachLimited(noteIds, async (id) => {
    const note = await getNote(id);
    const result = await saveNote(id, {
      tagIds: (note.tagIds ?? []).filter((tagId) => !hidden.has(tagId)),
    });
    if (result.status !== "saved") throw new Error("The note didn't change");
  });
}
