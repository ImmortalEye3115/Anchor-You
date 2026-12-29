import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Patch,
  Post,
  Put,
  Req,
  UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import {
  RemoveNotesPinDto,
  SetNotesPinDto,
  UpdateNotesPinDto,
  VerifyNotesPinDto,
} from './dto/notes-pin.dto';
import { NotesPinService } from './notes-pin.service';

@Controller('api/notes-pin')
@UseGuards(JwtAuthGuard)
export class NotesPinController {
  constructor(private readonly notesPinService: NotesPinService) {}

  @Get()
  status(@Req() request: Request, @CurrentUser('id') userId: string) {
    return this.notesPinService.status(request, userId);
  }

  @Put()
  set(
    @Req() request: Request,
    @CurrentUser('id') userId: string,
    @Body() dto: SetNotesPinDto,
  ) {
    return this.notesPinService.set(request, userId, dto);
  }

  @Patch()
  update(
    @Req() request: Request,
    @CurrentUser('id') userId: string,
    @Body() dto: UpdateNotesPinDto,
  ) {
    return this.notesPinService.update(request, userId, dto);
  }

  @HttpCode(HttpStatus.OK)
  @Post('remove')
  remove(
    @Req() request: Request,
    @CurrentUser('id') userId: string,
    @Body() dto: RemoveNotesPinDto,
  ) {
    return this.notesPinService.remove(request, userId, dto);
  }

  @HttpCode(HttpStatus.OK)
  @Post('verify')
  verify(@CurrentUser('id') userId: string, @Body() dto: VerifyNotesPinDto) {
    return this.notesPinService.verify(userId, dto);
  }
}
