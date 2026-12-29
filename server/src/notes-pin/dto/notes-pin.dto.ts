import { IsBoolean, IsOptional, IsString, Matches } from 'class-validator';

const PIN = /^\d{4,12}$/;

/** Who is there: the password, or the PIN of an account that has none. */
class ProofDto {
  @IsOptional()
  @IsString()
  password?: string;

  @IsOptional()
  @IsString()
  currentPin?: string;
}

export class SetNotesPinDto extends ProofDto {
  @Matches(PIN)
  pin: string;
}

export class RemoveNotesPinDto extends ProofDto {}

export class UpdateNotesPinDto {
  @IsOptional()
  @IsBoolean()
  isFallback?: boolean;

  @IsOptional()
  @IsBoolean()
  wasOffered?: boolean;
}

export class VerifyNotesPinDto {
  @IsString()
  pin: string;

  /** The note to open; without one, all of them. */
  @IsOptional()
  @IsString()
  noteId?: string;
}
