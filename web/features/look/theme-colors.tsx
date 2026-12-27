"use client";

import * as ToggleGroup from "@radix-ui/react-toggle-group";
import { Check, Plus } from "lucide-react";
import * as React from "react";
import { AnchorLogo } from "@/components/layout/anchor-logo";
import { Button } from "@/components/ui/button";
import { ConfirmationDialog } from "@/components/ui/confirmation-dialog";
import { Field } from "@/components/ui/field";
import { Input } from "@/components/ui/input";
import {
  Popover,
  PopoverContent,
  PopoverTitle,
  PopoverTrigger,
} from "@/components/ui/popover";
import { Tip } from "@/components/ui/tooltip";
import { cn } from "@/lib/utils";
import { BLUE, colorName, ORIGINAL, parseColor, SWATCHES } from "./theme-css";
import { useLook, useSaveDefault } from "./use-look";

const swatchClass =
  "relative grid size-10 cursor-pointer place-items-center overflow-hidden rounded-full border-0 p-0 outline-offset-2 transition-shadow";

function CustomColor({
  color,
  onUse,
}: {
  color: string;
  onUse: (color: string) => void;
}) {
  const [isOpen, setIsOpen] = React.useState(false);
  const [text, setText] = React.useState("");
  const parsed = parseColor(text);
  return (
    <Popover
      open={isOpen}
      onOpenChange={(open) => {
        setIsOpen(open);
        if (open) setText(color === ORIGINAL ? BLUE : color);
      }}
    >
      <Tip label="Custom color">
        <PopoverTrigger asChild>
          <button
            type="button"
            aria-label="Custom color"
            className={cn(
              swatchClass,
              "bg-muted text-muted-foreground hover:text-foreground [&_svg]:size-4.5",
            )}
          >
            <Plus aria-hidden />
          </button>
        </PopoverTrigger>
      </Tip>
      <PopoverContent className="w-72 p-4" sheetOnPhone>
        <form
          className="grid gap-3.5"
          onSubmit={(e) => {
            e.preventDefault();
            if (!parsed) return;
            onUse(parsed);
            setIsOpen(false);
          }}
        >
          <PopoverTitle className="m-0 text-title">Custom color</PopoverTitle>
          <input
            type="color"
            aria-label="Pick a color"
            value={(parsed ?? BLUE).toLowerCase()}
            onChange={(e) => setText(e.target.value.toUpperCase())}
            className="h-14 w-full cursor-pointer rounded-lg border-0 bg-transparent p-0 [&::-moz-color-swatch]:rounded-lg [&::-moz-color-swatch]:border-0 [&::-webkit-color-swatch-wrapper]:p-0 [&::-webkit-color-swatch]:rounded-lg [&::-webkit-color-swatch]:border-0"
          />
          <Field
            label="Hex or RGB"
            error={
              text && !parsed ? "Type it like #374A8B or 55, 74, 139." : null
            }
          >
            <Input
              value={text}
              autoComplete="off"
              spellCheck={false}
              onChange={(e) => setText(e.target.value)}
            />
          </Field>
          <Button type="submit" disabled={!parsed}>
            Use this color
          </Button>
        </form>
      </PopoverContent>
    </Popover>
  );
}

export function ThemeColors() {
  const look = useLook();
  const saveDefault = useSaveDefault();
  const [isRestoring, setIsRestoring] = React.useState(false);
  if (!look) return <div className="h-23" />;
  const { color, defaultColor, pickColor } = look;
  const isCustom = !SWATCHES.some(({ value }) => value === color);
  const shown = [
    ...SWATCHES,
    ...(isCustom ? [{ value: color, name: color }] : []),
  ];
  return (
    <div className="grid gap-3.5">
      <div className="flex flex-wrap gap-2.5">
        <ToggleGroup.Root
          type="single"
          aria-label="Theme color"
          value={color}
          onValueChange={(value) => value && pickColor(value)}
          className="contents"
        >
          {shown.map(({ value, name }) => {
            const isPicked = value === color;
            return (
              <Tip key={value} label={name}>
                <ToggleGroup.Item
                  value={value}
                  aria-label={name}
                  className={cn(
                    swatchClass,
                    isPicked &&
                      "shadow-[0_0_0_2px_var(--card),0_0_0_4px_var(--accent-strong)]",
                  )}
                  style={
                    value === ORIGINAL
                      ? {
                          background:
                            "linear-gradient(135deg,#ef8354 50%,#2d3142 50%)",
                        }
                      : { background: value }
                  }
                >
                  {isPicked && (
                    <Check aria-hidden className="size-4.5 text-white" />
                  )}
                </ToggleGroup.Item>
              </Tip>
            );
          })}
        </ToggleGroup.Root>
        <CustomColor color={color} onUse={pickColor} />
      </div>
      <div className="flex flex-wrap items-center gap-2.5">
        <AnchorLogo className="size-8 rounded-sm" />
        <span className="min-w-40 flex-1 text-meta text-muted-foreground">
          {color === defaultColor
            ? `${colorName(color)} is the default on all your devices.`
            : `${colorName(color)}, only in this browser. The default is ${colorName(defaultColor)}.`}
        </span>
        <Button
          variant="secondary"
          disabled={color === defaultColor || saveDefault.isPending}
          onClick={() =>
            saveDefault.mutate({
              changes: { themeColor: color },
              done: `${colorName(color)} is now the default`,
            })
          }
        >
          Set as default
        </Button>
        <Button
          variant="quiet"
          disabled={
            (color === BLUE && defaultColor === BLUE) || saveDefault.isPending
          }
          onClick={() => setIsRestoring(true)}
        >
          Restore default
        </Button>
      </div>
      <ConfirmationDialog
        open={isRestoring}
        onOpenChange={setIsRestoring}
        variant="primary"
        title="Restore the default color?"
        description="All your devices go back to Blue, or to the wallpaper’s colors on phones that use them."
        confirmLabel="Restore default"
        onConfirm={() => {
          setIsRestoring(false);
          saveDefault.mutate({
            changes: { themeColor: null },
            done: "Default color restored",
          });
        }}
      />
    </div>
  );
}
