import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsNotEmpty,
  IsOptional,
  IsString,
} from 'class-validator';
import { BULK_MAX_NOTE_IDS } from '../../notes/constants/notes.constants';

export class SetLockDto {
  @IsArray()
  @ArrayMaxSize(BULK_MAX_NOTE_IDS)
  @IsString({ each: true })
  @IsNotEmpty({ each: true })
  noteIds: string[];

  @IsBoolean()
  isLocked: boolean;

  @IsOptional()
  @IsBoolean()
  showTitle?: boolean;

  @IsOptional()
  @IsBoolean()
  isSearchable?: boolean;
}
