import { queryOptions } from "@tanstack/react-query";
import { api } from "@/lib/api/client";

export interface UploadedFont {
  id: string;
  name: string;
  files: {
    id: string;
    weight: number;
    isItalic: boolean;
    isVariable: boolean;
  }[];
}

/** What the account has chosen for all its devices. */
export interface LookDefaults {
  themeColor: string | null;
  themeRevision: number;
  font: string | null;
  fontRevision: number;
}

export type LookChanges = Partial<LookDefaults>;

// Another device may set a default at any time.
const freshness = { staleTime: 0, refetchOnWindowFocus: true } as const;

export const lookDefaultsQuery = queryOptions({
  queryKey: ["look-defaults"],
  queryFn: () => api.get("api/preferences").json<LookDefaults>(),
  ...freshness,
});

export const uploadedFontsQuery = queryOptions({
  queryKey: ["fonts"],
  queryFn: () => api.get("api/fonts").json<UploadedFont[]>(),
  ...freshness,
});

export function saveLookDefaults(changes: LookChanges): Promise<LookDefaults> {
  return api.patch("api/preferences", { json: changes }).json<LookDefaults>();
}

export function uploadFont(files: File[]): Promise<UploadedFont> {
  const body = new FormData();
  for (const file of files) body.append("files", file);
  return api.post("api/fonts", { body, timeout: false }).json<UploadedFont>();
}

export async function deleteFont(fontId: string): Promise<void> {
  await api.delete(`api/fonts/${fontId}`);
}
