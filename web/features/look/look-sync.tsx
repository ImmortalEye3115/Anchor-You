"use client";

import { useQuery } from "@tanstack/react-query";
import * as React from "react";
import { uploadedFontsQuery } from "./api";
import { applyLook } from "./apply";
import { BUILT_IN_FONTS, loadFont, USUAL_FONT } from "./fonts";
import { useLook } from "./use-look";

/** Keeps the page in the colors and font of this account and browser. */
export function LookSync() {
  const look = useLook();
  const { data: fonts } = useQuery(uploadedFontsQuery);
  const color = look?.color;
  const wanted = look?.font;
  const isBuiltIn = BUILT_IN_FONTS.some(({ id }) => id === wanted);
  const uploaded = fonts?.find(({ id }) => id === wanted);
  // A font that was deleted leaves the usual one.
  const font = isBuiltIn || uploaded || !fonts ? wanted : USUAL_FONT;

  React.useEffect(() => {
    if (uploaded) loadFont(uploaded).catch(() => {});
  }, [uploaded]);

  React.useLayoutEffect(() => {
    if (color && font) applyLook(color, font);
  }, [color, font]);

  return null;
}
