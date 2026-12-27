import {
  BadRequestException,
  Inject,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import type { ConfigType } from '@nestjs/config';
import { randomUUID } from 'crypto';
import { createReadStream } from 'fs';
import * as fs from 'fs/promises';
import * as path from 'path';
import { StorageConfig } from '../config/configuration';
import { PreferencesService } from '../preferences/preferences.service';
import { PrismaService } from '../prisma/prisma.service';
import { type FontFacts, readFontFile } from './font-file.util';
import { fontDir, removeFontDir } from './font-storage.util';

export const FONT_MAX_FILE_SIZE = 20 * 1024 * 1024;
export const FONT_MAX_FILES = 20;
const MAX_FONTS = 50;

type StoredFile = Omit<FontFacts, 'family'> & { id: string; size: number };

export interface UploadedFont {
  id: string;
  name: string;
  files: StoredFile[];
}

/** One row of the settings table for each account, so nothing is migrated. */
export const fontsKey = (userId: string) => `fonts:${userId}`;

@Injectable()
export class FontsService {
  private readonly logger = new Logger(FontsService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly preferences: PreferencesService,
    @Inject(StorageConfig.KEY)
    private readonly storageConfig: ConfigType<typeof StorageConfig>,
  ) {}

  async findAll(userId: string): Promise<UploadedFont[]> {
    const row = await this.prisma.settings.findUnique({
      where: { key: fontsKey(userId) },
    });
    return row ? (JSON.parse(row.value) as UploadedFont[]) : [];
  }

  /** The files of one family, such as its regular, bold and italic. */
  async upload(
    userId: string,
    uploads: Express.Multer.File[],
  ): Promise<UploadedFont> {
    if (!uploads.length) throw new BadRequestException('No font files');
    const read = uploads.map((upload) => {
      const facts = readFontFile(upload.buffer);
      if (!facts) {
        throw new BadRequestException(
          `${upload.originalname} is not a .ttf or .otf font`,
        );
      }
      return { facts, buffer: upload.buffer };
    });
    const fonts = await this.findAll(userId);
    if (fonts.length >= MAX_FONTS) {
      throw new BadRequestException('Delete a font before adding another');
    }

    const regular = [...read].sort(
      (a, b) =>
        Number(a.facts.isItalic) - Number(b.facts.isItalic) ||
        Math.abs(a.facts.weight - 400) - Math.abs(b.facts.weight - 400),
    )[0];
    const font: UploadedFont = {
      id: randomUUID(),
      name: regular.facts.family,
      files: [],
    };
    const dir = fontDir(this.storageConfig.fontsDir, userId, font.id);
    try {
      await fs.mkdir(dir, { recursive: true });
      for (const { facts, buffer } of read) {
        const { family: _, ...details } = facts;
        const file = { id: randomUUID(), size: buffer.length, ...details };
        await fs.writeFile(this.pathOf(userId, font.id, file), buffer);
        font.files.push(file);
      }
      await this.save(userId, [...(await this.findAll(userId)), font]);
    } catch (error) {
      await removeFontDir(
        this.storageConfig.fontsDir,
        userId,
        this.logger,
        font.id,
      );
      throw error;
    }
    return font;
  }

  async openFile(userId: string, fontId: string, fileId: string) {
    const font = (await this.findAll(userId)).find(({ id }) => id === fontId);
    const file = font?.files.find(({ id }) => id === fileId);
    if (!font || !file) throw new NotFoundException('Font not found');
    const filePath = this.pathOf(userId, font.id, file);
    try {
      await fs.access(filePath);
    } catch {
      throw new NotFoundException('Font file not found');
    }
    return { stream: createReadStream(filePath), file };
  }

  async remove(userId: string, fontId: string): Promise<void> {
    const fonts = await this.findAll(userId);
    if (!fonts.some(({ id }) => id === fontId)) {
      throw new NotFoundException('Font not found');
    }
    await this.save(
      userId,
      fonts.filter(({ id }) => id !== fontId),
    );
    if ((await this.preferences.find(userId)).font === fontId) {
      await this.preferences.update(userId, { font: null });
    }
    await removeFontDir(
      this.storageConfig.fontsDir,
      userId,
      this.logger,
      fontId,
    );
  }

  private pathOf(
    userId: string,
    fontId: string,
    file: Pick<StoredFile, 'id' | 'extension'>,
  ): string {
    return path.join(
      fontDir(this.storageConfig.fontsDir, userId, fontId),
      `${file.id}.${file.extension}`,
    );
  }

  private async save(userId: string, fonts: UploadedFont[]): Promise<void> {
    const key = fontsKey(userId);
    const value = JSON.stringify(fonts);
    await this.prisma.settings.upsert({
      where: { key },
      update: { value },
      create: { key, value },
    });
  }
}
