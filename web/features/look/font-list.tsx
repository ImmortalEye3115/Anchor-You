"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { HTTPError } from "ky";
import { Check, Star, Trash2, Upload } from "lucide-react";
import * as React from "react";
import { Button } from "@/components/ui/button";
import { ConfirmationDialog } from "@/components/ui/confirmation-dialog";
import { toast } from "@/components/ui/toast";
import { Tip } from "@/components/ui/tooltip";
import { cn } from "@/lib/utils";
import {
  deleteFont,
  lookDefaultsQuery,
  type UploadedFont,
  uploadedFontsQuery,
  uploadFont,
} from "./api";
import { BUILT_IN_FONTS, fontFamily, loadFont } from "./fonts";
import { useLook, useSaveDefault } from "./use-look";

const NO_FONTS: UploadedFont[] = [];

const rowButton =
  "grid size-9 flex-none cursor-pointer place-items-center rounded-md border-0 bg-transparent p-0 text-muted-foreground hover:bg-foreground/6 hover:text-foreground [&_svg]:size-4.5";

export function FontList() {
  const queryClient = useQueryClient();
  const look = useLook();
  const { data: uploaded = NO_FONTS } = useQuery(uploadedFontsQuery);
  const saveDefault = useSaveDefault();
  const fileInput = React.useRef<HTMLInputElement>(null);
  const [removing, setRemoving] = React.useState<UploadedFont | null>(null);

  // Each row is drawn in its own font.
  React.useEffect(() => {
    for (const font of uploaded) loadFont(font).catch(() => {});
  }, [uploaded]);

  const upload = useMutation({
    mutationFn: uploadFont,
    onSuccess: (font) => {
      queryClient.setQueryData(uploadedFontsQuery.queryKey, (fonts = []) => [
        ...fonts,
        font,
      ]);
      look?.pickFont(font.id);
      toast.success(`${font.name} added`);
    },
    onError: (error) =>
      toast.error(
        error instanceof HTTPError && error.response.status === 400
          ? "That isn’t a .ttf or .otf font"
          : "Couldn’t upload the font",
      ),
  });
  const remove = useMutation({
    mutationFn: (font: UploadedFont) => deleteFont(font.id),
    onSuccess: () => {
      setRemoving(null);
      void queryClient.invalidateQueries(uploadedFontsQuery);
      void queryClient.invalidateQueries(lookDefaultsQuery);
    },
    onError: () => toast.error("Couldn’t delete the font"),
  });

  if (!look) return null;
  const { font: picked, defaultFont, pickFont } = look;
  const rows = [...BUILT_IN_FONTS, ...uploaded];
  return (
    <div className="grid gap-3">
      <div className="rounded-lg bg-background px-4 py-3">
        <b className="block text-heading">Weekend in Lisbon</b>
        <span className="text-lead">
          Pack light. The hills are steep, and the trams fill up by nine.
        </span>
      </div>
      <ul className="m-0 grid list-none gap-px p-0" aria-label="Fonts">
        {rows.map(({ id, name }) => {
          const isPicked = id === picked;
          const isDefault = id === defaultFont;
          const own = uploaded.find((font) => font.id === id);
          return (
            <li key={id} className="flex items-center gap-1">
              <button
                type="button"
                aria-pressed={isPicked}
                onClick={() => pickFont(id)}
                style={{ fontFamily: fontFamily(id) }}
                className={cn(
                  "flex h-11 min-w-0 flex-1 cursor-pointer items-center gap-2.5 rounded-md border-0 bg-transparent px-2.5 text-left text-foreground text-row hover:bg-foreground/6",
                  isPicked && "bg-foreground/6 font-semibold",
                )}
              >
                <span className="min-w-0 flex-1 truncate">{name}</span>
                {isPicked && (
                  <Check
                    aria-hidden
                    className="size-4.5 flex-none text-accent-strong"
                  />
                )}
              </button>
              {own && (
                <Tip label={`Delete ${name}`}>
                  <button
                    type="button"
                    aria-label={`Delete ${name}`}
                    className={rowButton}
                    onClick={() => setRemoving(own)}
                  >
                    <Trash2 aria-hidden />
                  </button>
                </Tip>
              )}
              <Tip
                label={
                  isDefault ? "Default on all your devices" : "Set as default"
                }
              >
                <button
                  type="button"
                  aria-label={`Use ${name} on all your devices`}
                  aria-pressed={isDefault}
                  disabled={saveDefault.isPending}
                  className={cn(
                    rowButton,
                    isDefault && "text-accent-strong [&_svg]:fill-current",
                  )}
                  onClick={() => {
                    if (isDefault && isPicked) return;
                    saveDefault.mutate({
                      changes: { font: id },
                      done: `Default font set to ${name}`,
                    });
                  }}
                >
                  <Star aria-hidden />
                </button>
              </Tip>
            </li>
          );
        })}
      </ul>
      <div className="flex flex-wrap items-center gap-3">
        <Button
          variant="secondary"
          busy={upload.isPending && "Uploading…"}
          onClick={() => fileInput.current?.click()}
        >
          <Upload aria-hidden />
          Upload font
        </Button>
        <span className="min-w-40 flex-1 text-meta text-muted-foreground">
          .ttf or .otf. Pick the regular, bold and italic files together.
        </span>
        <input
          ref={fileInput}
          type="file"
          hidden
          multiple
          accept=".ttf,.otf"
          aria-label="Font files"
          onChange={(e) => {
            const files = [...(e.target.files ?? [])];
            e.target.value = "";
            if (files.length) upload.mutate(files);
          }}
        />
      </div>
      <ConfirmationDialog
        open={!!removing}
        onOpenChange={(open) => !open && setRemoving(null)}
        title={`Delete ${removing?.name}?`}
        description="Devices that use it go back to the usual font."
        confirmLabel="Delete font"
        busyLabel="Deleting…"
        isPending={remove.isPending}
        onConfirm={() => removing && remove.mutate(removing)}
      />
    </div>
  );
}
