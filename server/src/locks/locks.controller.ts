import { Body, Controller, Put, Req, UseGuards } from '@nestjs/common';
import type { Request } from 'express';
import { AuthGuard } from '../auth/auth.guard';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { SetLockDto } from './dto/set-lock.dto';
import { LocksService } from './locks.service';

@Controller('api/locks')
@UseGuards(AuthGuard)
export class LocksController {
  constructor(private readonly locksService: LocksService) {}

  @Put()
  setLock(
    @Req() request: Request,
    @CurrentUser('id') userId: string,
    @Body() dto: SetLockDto,
  ) {
    return this.locksService.setLock(request, userId, dto);
  }
}
