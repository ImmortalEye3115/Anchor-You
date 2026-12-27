import { IsOptional, IsString } from 'class-validator';

export class VerifyPasswordDto {
  @IsString()
  password: string;

  /** The note to open; without one, everything of the account. */
  @IsOptional()
  @IsString()
  noteId?: string;
}
