export interface Tag {
  id: string;
  name: string;
  /** Null is the plain gray “#”. */
  color?: string | null;
  /** In place of the “#”. */
  emoji?: string | null;
  version: number;
  updatedAt?: string;
  _count?: {
    notes: number;
  };
}

export type TagLabel = Pick<Tag, "id" | "name" | "color" | "emoji">;

export interface CreateTagDto {
  name: string;
  color?: string | null;
  emoji?: string | null;
}

export interface UpdateTagDto {
  name?: string;
  color?: string | null;
  /** Null goes back to the “#”. */
  emoji?: string | null;
  baseVersion?: number;
}
