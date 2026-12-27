import type { Logger } from '@nestjs/common';
import * as fs from 'fs/promises';
import * as path from 'path';

export const fontDir = (fontsDir: string, userId: string, fontId?: string) =>
  path.join(fontsDir, userId, ...(fontId ? [fontId] : []));

/** Removes one font, or everything the person uploaded. Never throws. */
export async function removeFontDir(
  fontsDir: string,
  userId: string,
  logger: Logger,
  fontId?: string,
): Promise<void> {
  const dir = fontDir(fontsDir, userId, fontId);
  try {
    await fs.rm(dir, { recursive: true, force: true });
  } catch (error) {
    logger.warn(`Failed to remove ${dir}: ${String(error)}`);
  }
}
