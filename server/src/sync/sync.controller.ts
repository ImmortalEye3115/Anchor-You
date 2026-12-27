import {
  Body,
  ForbiddenException,
  Controller,
  HttpCode,
  HttpStatus,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { isBrowserRequest } from '../auth/unlock-token.service';
import { SyncService } from './sync.service';
import { SyncRequestDto } from './dto/sync-request.dto';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { AuthGuard } from '../auth/auth.guard';
import { ClientProtocol } from '../common/protocol/client-protocol.decorator';

@Controller('api/sync')
@UseGuards(AuthGuard)
export class SyncController {
  constructor(private readonly syncService: SyncService) {}

  @Post()
  @HttpCode(HttpStatus.OK)
  sync(
    @Req() request: Request,
    @CurrentUser('id') userId: string,
    @Body() dto: SyncRequestDto,
    @ClientProtocol() protocol?: number,
  ) {
    // The mobile apps sync whole notes and guard locked ones themselves; the web
    // app never syncs, so nothing in a browser may read them this way.
    if (isBrowserRequest(request)) {
      throw new ForbiddenException('Sync is for the mobile apps');
    }
    return this.syncService.sync(userId, dto, protocol);
  }
}
