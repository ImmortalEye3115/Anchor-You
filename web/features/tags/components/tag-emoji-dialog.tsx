"use client";

import {
  Dialog,
  DialogBody,
  DialogContent,
  DialogTitle,
} from "@/components/ui/dialog";
import type { Tag } from "../types";
import { EmojiPicker } from "./emoji-picker";

export function TagEmojiDialog({
  tag,
  onPick,
  onClose,
}: {
  tag: Tag;
  onPick: (emoji: string | null) => void;
  onClose: () => void;
}) {
  return (
    <Dialog open onOpenChange={(open) => !open && onClose()}>
      <DialogContent>
        <DialogTitle>Icon for “{tag.name}”</DialogTitle>
        <DialogBody>
          <EmojiPicker
            value={tag.emoji ?? null}
            onPick={(emoji) => {
              if (emoji !== (tag.emoji ?? null)) onPick(emoji);
              onClose();
            }}
          />
        </DialogBody>
      </DialogContent>
    </Dialog>
  );
}
