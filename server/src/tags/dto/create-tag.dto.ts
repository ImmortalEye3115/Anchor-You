import { IsString, IsOptional, IsNotEmpty } from 'class-validator';
import { IsEmoji } from '../utils/is-emoji.util';

export class CreateTagDto {
  @IsString()
  @IsNotEmpty()
  name: string;

  // Null is the plain gray “#”.
  @IsString()
  @IsOptional()
  color?: string | null;

  // Null goes back to the “#”.
  @IsEmoji()
  @IsOptional()
  emoji?: string | null;
}
