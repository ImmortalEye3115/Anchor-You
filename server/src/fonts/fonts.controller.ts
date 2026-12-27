import {
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  Post,
  Res,
  StreamableFile,
  UploadedFiles,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FilesInterceptor } from '@nestjs/platform-express';
import type { Express, Response } from 'express';
import { memoryStorage } from 'multer';
import { AuthGuard } from '../auth/auth.guard';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import {
  FONT_MAX_FILE_SIZE,
  FONT_MAX_FILES,
  FontsService,
} from './fonts.service';

@Controller('api/fonts')
@UseGuards(AuthGuard)
export class FontsController {
  constructor(private readonly fontsService: FontsService) {}

  @Get()
  findAll(@CurrentUser('id') userId: string) {
    return this.fontsService.findAll(userId);
  }

  @Post()
  @UseInterceptors(
    FilesInterceptor('files', FONT_MAX_FILES, {
      storage: memoryStorage(),
      limits: { fileSize: FONT_MAX_FILE_SIZE },
    }),
  )
  upload(
    @CurrentUser('id') userId: string,
    @UploadedFiles() files: Express.Multer.File[] | undefined,
  ) {
    return this.fontsService.upload(userId, files ?? []);
  }

  @Get(':fontId/files/:fileId')
  async serveFile(
    @CurrentUser('id') userId: string,
    @Param('fontId') fontId: string,
    @Param('fileId') fileId: string,
    @Res({ passthrough: true }) res: Response,
  ) {
    const { stream, file } = await this.fontsService.openFile(
      userId,
      fontId,
      fileId,
    );
    res.set({
      'Content-Type': `font/${file.extension}`,
      'Content-Length': file.size.toString(),
      'Cache-Control': 'private, max-age=31536000, immutable',
      'X-Content-Type-Options': 'nosniff',
    });
    return new StreamableFile(stream);
  }

  @Delete(':fontId')
  @HttpCode(HttpStatus.NO_CONTENT)
  remove(@CurrentUser('id') userId: string, @Param('fontId') fontId: string) {
    return this.fontsService.remove(userId, fontId);
  }
}
