import { Controller, Get, Query, Req, Res, UseGuards } from '@nestjs/common';
import type { Request, Response } from 'express';
import { ExportService } from './export.service';
import { ExportQueryDto } from './dto/export-query.dto';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { LocksService } from '../locks/locks.service';
import { AuthGuard } from '../auth/auth.guard';

@Controller('api/export')
@UseGuards(AuthGuard)
export class ExportController {
  constructor(
    private readonly exportService: ExportService,
    private readonly locksService: LocksService,
  ) {}

  @Get()
  async export(
    @Req() request: Request,
    @CurrentUser('id') userId: string,
    @Query() query: ExportQueryDto,
    @Res() res: Response,
  ): Promise<void> {
    const access = await this.locksService.accessOf(request, userId);
    await this.exportService.streamExport(
      userId,
      res,
      query.format ?? 'anchor',
      access && !access.unlocks.isAccountOpen ? access.tagIds.lock : undefined,
    );
  }
}
