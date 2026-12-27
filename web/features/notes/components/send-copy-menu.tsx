"use client";

import { ArrowLeft, ClipboardCopy, FileText, FileType } from "lucide-react";
import * as React from "react";
import { MarkdownIcon } from "@/components/icons";
import {
  DropdownMenuItem,
  DropdownMenuSeparator,
} from "@/components/ui/dropdown-menu";
import type { CopyFormat } from "../note-copy";

const FORMATS: [CopyFormat, string, React.ReactNode][] = [
  ["copy", "Copy text", <ClipboardCopy key="copy" />],
  ["text", "Text file (.txt)", <FileText key="text" />],
  ["markdown", "Markdown (.md)", <MarkdownIcon key="markdown" />],
  ["pdf", "PDF", <FileType key="pdf" />],
];

/** Takes the menu's place while the formats are open. */
export function SendCopyMenu({
  onSend,
  onBack,
}: {
  onSend: (format: CopyFormat) => void;
  onBack: () => void;
}) {
  const backRef = React.useRef<HTMLDivElement>(null);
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
        Send a copy
      </DropdownMenuItem>
      <DropdownMenuSeparator />
      {FORMATS.map(([format, label, icon]) => (
        <DropdownMenuItem key={format} onSelect={() => onSend(format)}>
          {icon}
          {label}
        </DropdownMenuItem>
      ))}
    </>
  );
}
