"use client";

import { ChevronDown, Download, FileText, FolderArchive } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { toast } from "@/components/ui/toast";
import { useAuthStore } from "@/features/auth/store";
import { askForPassword } from "@/features/locked-notes/store";
import { downloadExport } from "../api";
import type { ExportFormat } from "../types";

const CHOICES = [
  {
    format: "anchor",
    label: "Anchor backup (.zip)",
    hint: "Everything, to restore later: notes, tags and attachments",
    icon: FolderArchive,
  },
  {
    format: "markdown",
    label: "Markdown files (.zip)",
    hint: "Plain .md files for Obsidian, Nextcloud Notes and others",
    icon: FileText,
  },
] as const;

async function startExport(format: ExportFormat) {
  const hasPassword = useAuthStore.getState().user?.hasPassword !== false;
  const unlockToken = hasPassword
    ? await askForPassword({
        title: "Confirm it’s you",
        description: "The export has all your notes, including locked ones.",
        confirmLabel: "Export",
      })
    : undefined;
  if (unlockToken === null) return;
  await toast
    .promise(downloadExport(format, unlockToken), {
      loading: "Preparing your export…",
      success: hasPassword
        ? "Export downloaded"
        : "Export downloaded, without your locked notes",
      error: "Couldn’t export your notes",
      retry: () => void startExport(format),
    })
    .catch(() => {});
}

export function ExportMenu() {
  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <Button variant="secondary">
          <Download aria-hidden />
          Export
          <ChevronDown aria-hidden className="-mr-1 text-muted-foreground" />
        </Button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="w-72">
        {CHOICES.map((choice) => (
          <DropdownMenuItem
            key={choice.format}
            className="items-start py-2 [&>svg]:mt-0.5"
            onSelect={() => void startExport(choice.format)}
          >
            <choice.icon />
            <span className="grid gap-0.5 whitespace-normal leading-[1.35]">
              {choice.label}
              <small className="text-muted-foreground text-small">
                {choice.hint}
              </small>
            </span>
          </DropdownMenuItem>
        ))}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
