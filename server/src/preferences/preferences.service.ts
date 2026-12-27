import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import type { UpdatePreferencesDto } from './dto/update-preferences.dto';

export interface Preferences {
  lockShowsTitle: boolean;
  lockIsSearchable: boolean;
  themeColor: string | null;
  /**
   * Changes with every new default. A device's own pick counts only while the
   * revision it was made at does, so a new default reaches every device.
   */
  themeRevision: number;
  font: string | null;
  fontRevision: number;
}

const DEFAULTS: Preferences = {
  lockShowsTitle: false,
  lockIsSearchable: false,
  themeColor: null,
  themeRevision: 0,
  font: null,
  fontRevision: 0,
};

/** One row of the settings table for each account, so nothing is migrated. */
export const preferencesKey = (userId: string) => `preferences:${userId}`;

/** What a person chose for all their devices. */
@Injectable()
export class PreferencesService {
  constructor(private readonly prisma: PrismaService) {}

  async find(userId: string): Promise<Preferences> {
    const row = await this.prisma.settings.findUnique({
      where: { key: preferencesKey(userId) },
    });
    return { ...DEFAULTS, ...parse(row?.value) };
  }

  async update(
    userId: string,
    changes: UpdatePreferencesDto,
  ): Promise<Preferences> {
    const key = preferencesKey(userId);
    const { themeColor, font, ...others } = changes;
    const next: Preferences = {
      ...(await this.find(userId)),
      ...(themeColor !== undefined && {
        themeColor,
        themeRevision: Date.now(),
      }),
      ...(font !== undefined && { font, fontRevision: Date.now() }),
      ...Object.fromEntries(
        Object.entries(others).filter(([, value]) => value != null),
      ),
    };
    const value = JSON.stringify(next);
    await this.prisma.settings.upsert({
      where: { key },
      update: { value },
      create: { key, value },
    });
    return next;
  }
}

function parse(value: string | undefined): Partial<Preferences> {
  if (!value) return {};
  try {
    return JSON.parse(value) as Partial<Preferences>;
  } catch {
    return {};
  }
}
