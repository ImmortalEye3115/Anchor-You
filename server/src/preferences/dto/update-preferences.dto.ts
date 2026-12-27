import { IsBoolean, IsOptional } from 'class-validator';

export class UpdatePreferencesDto {
  /** Whether a note that gets locked keeps its title in sight. */
  @IsOptional()
  @IsBoolean()
  lockShowsTitle?: boolean;

  /** Whether a search finds a note that gets locked, by its title. */
  @IsOptional()
  @IsBoolean()
  lockIsSearchable?: boolean;
}
