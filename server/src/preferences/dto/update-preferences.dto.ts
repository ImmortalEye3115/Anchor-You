import { IsBoolean, IsInt, IsOptional, Matches, Min } from 'class-validator';

export class UpdatePreferencesDto {
  /** Whether a note that gets locked keeps its title in sight. */
  @IsOptional()
  @IsBoolean()
  lockShowsTitle?: boolean;

  /** Whether a search finds a note that gets locked, by its title. */
  @IsOptional()
  @IsBoolean()
  lockIsSearchable?: boolean;

  /** A color, or `anchor` for Anchor's own look; null for the app's default. */
  @IsOptional()
  @Matches(/^(#[0-9A-F]{6}|anchor)$/)
  themeColor?: string | null;

  /** Only to undo: brings back what devices had picked at that revision. */
  @IsOptional()
  @IsInt()
  @Min(0)
  themeRevision?: number;

  /** `sans`, `serif`, `mono`, `system` or the id of an uploaded font. */
  @IsOptional()
  @Matches(/^[\w-]{1,64}$/)
  font?: string | null;

  @IsOptional()
  @IsInt()
  @Min(0)
  fontRevision?: number;
}
