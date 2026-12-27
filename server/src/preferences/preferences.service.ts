import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import type { UpdatePreferencesDto } from './dto/update-preferences.dto';

export interface Preferences {
  lockShowsTitle: boolean;
  lockIsSearchable: boolean;
}

const DEFAULTS: Preferences = {
  lockShowsTitle: false,
  lockIsSearchable: false,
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
    const next: Preferences = {
      ...(await this.find(userId)),
      ...Object.fromEntries(
        Object.entries(changes).filter(([, value]) => value != null),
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
