import {
  Body,
  Controller,
  Get,
  Put,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { AuthGuard } from '../auth/auth.guard';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { SetLockDto } from './dto/set-lock.dto';
import { LocksService } from './locks.service';

@Controller('api/locks')
@UseGuards(AuthGuard)
export class LocksController {
  constructor(private readonly locksService: LocksService) {}

  /** The locked notes a search may find, for pages that don't have the titles. */
  @Get('search')
  search(@CurrentUser('id') userId: string, @Query('q') term?: string) {
    return this.locksService.search(userId, term?.trim() ?? '');
  }

  @Put()
  setLock(
    @Req() request: Request,
    @CurrentUser('id') userId: string,
    @Body() dto: SetLockDto,
  ) {
    return this.locksService.setLock(request, userId, dto);
  }
}
