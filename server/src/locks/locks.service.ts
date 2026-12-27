import { ForbiddenException, Injectable } from '@nestjs/common';
import type { Request } from 'express';
import { Prisma } from '../generated/prisma/client';
import { NoteState } from '../generated/prisma/enums';
import {
  isBrowserRequest,
  UnlockTokenService,
  type Unlocks,
} from '../auth/unlock-token.service';
import { noteAccessibleBy } from '../notes/constants/notes.constants';
import { PrismaService } from '../prisma/prisma.service';
import {
  noteEmissions,
  SyncEmitterService,
  tagEmission,
} from '../sync/sync-emitter.service';
import type { SetLockDto } from './dto/set-lock.dto';
import { LOCK_TAG_COLOR, LOCK_TAGS, type LockTag } from './locks.constants';

export type LockTagIds = Partial<Record<LockTag, string>>;

const LOCK_TAG_KEYS = Object.keys(LOCK_TAGS) as LockTag[];

/** What a browser may see of the person's locked notes. */
export interface LockAccess {
  tagIds: LockTagIds;
  unlocks: Unlocks;
}

export const isOpenIn = (unlocks: Unlocks, noteId: string): boolean =>
  unlocks.isAccountOpen || unlocks.noteIds.has(noteId);

@Injectable()
export class LocksService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly syncEmitter: SyncEmitterService,
    private readonly unlockTokens: UnlockTokenService,
  ) {}

  /** Null when nothing is held back: another app, or no locked notes. */
  async accessOf(request: Request, userId: string): Promise<LockAccess | null> {
    if (!isBrowserRequest(request)) return null;
    const tagIds = await this.findTagIds(this.prisma, userId);
    if (!tagIds.lock) return null;
    return { tagIds, unlocks: this.unlockTokens.read(request, userId) };
  }

  /** The lock's own tags on the note, by id. */
  async tagIdsOn(tagIds: LockTagIds, noteId: string): Promise<Set<string>> {
    const tags = await this.prisma.tag.findMany({
      where: {
        id: { in: Object.values(tagIds) },
        notes: { some: { id: noteId } },
      },
      select: { id: true },
    });
    return new Set(tags.map((tag) => tag.id));
  }

  async lockedAmong(tagIds: LockTagIds, noteIds: string[]): Promise<string[]> {
    if (!tagIds.lock || !noteIds.length) return [];
    const notes = await this.prisma.note.findMany({
      where: { id: { in: noteIds }, tags: { some: { id: tagIds.lock } } },
      select: { id: true },
    });
    return notes.map((note) => note.id);
  }

  async setLock(request: Request, userId: string, dto: SetLockDto) {
    const access = await this.accessOf(request, userId);
    const notes = await this.prisma.note.findMany({
      where: {
        id: { in: dto.noteIds },
        state: { not: NoteState.deleted },
        ...noteAccessibleBy(userId),
      },
      select: { id: true },
    });
    const noteIds = notes.map((note) => note.id);

    if (access) {
      const locked = await this.lockedAmong(access.tagIds, noteIds);
      if (locked.some((id) => !isOpenIn(access.unlocks, id))) {
        throw new ForbiddenException('Unlock the note first');
      }
    }

    const wanted: Record<LockTag, boolean> = {
      lock: dto.isLocked,
      showTitle: dto.isLocked && !!dto.showTitle,
      searchable: dto.isLocked && !!dto.isSearchable,
    };
    if (noteIds.length) {
      await this.prisma.$transaction(async (tx) => {
        const tagIds = await this.findTagIds(tx, userId);
        for (const key of LOCK_TAG_KEYS) {
          if (wanted[key])
            tagIds[key] ??= await this.createTag(tx, userId, key);
        }
        const idsOf = (isWanted: boolean) =>
          LOCK_TAG_KEYS.filter((key) => wanted[key] === isWanted).flatMap(
            (key) => (tagIds[key] ? [{ id: tagIds[key] }] : []),
          );
        for (const id of noteIds) {
          await tx.note.update({
            where: { id },
            data: { tags: { connect: idsOf(true), disconnect: idsOf(false) } },
          });
        }
        await this.syncEmitter.emit(
          tx,
          noteIds.flatMap((id) => noteEmissions([userId], id)),
        );
      });
    }

    return {
      count: noteIds.length,
      // Whoever could lock a note could read it, so undo asks for nothing.
      unlockTokens: Object.fromEntries(
        noteIds.map((id) => [id, this.unlockTokens.forNote(userId, id)]),
      ),
    };
  }

  async search(userId: string, term: string): Promise<{ noteIds: string[] }> {
    const tagIds = await this.findTagIds(this.prisma, userId);
    if (!term || !tagIds.lock || !tagIds.searchable) return { noteIds: [] };
    const notes = await this.prisma.note.findMany({
      where: {
        AND: [
          noteAccessibleBy(userId),
          { tags: { some: { id: tagIds.lock } } },
          { tags: { some: { id: tagIds.searchable } } },
        ],
        state: { not: NoteState.deleted },
        title: { contains: term, mode: 'insensitive' },
      },
      select: { id: true },
    });
    return { noteIds: notes.map((note) => note.id) };
  }

  private async findTagIds(
    db: Prisma.TransactionClient,
    userId: string,
  ): Promise<LockTagIds> {
    const tags = await db.tag.findMany({
      where: {
        userId,
        isDeleted: false,
        name: { in: Object.values(LOCK_TAGS) },
      },
      select: { id: true, name: true },
    });
    return Object.fromEntries(
      LOCK_TAG_KEYS.flatMap((key) => {
        const tag = tags.find(({ name }) => name === LOCK_TAGS[key]);
        return tag ? [[key, tag.id]] : [];
      }),
    );
  }

  private async createTag(
    tx: Prisma.TransactionClient,
    userId: string,
    key: LockTag,
  ): Promise<string> {
    const tag = await tx.tag.create({
      data: { userId, name: LOCK_TAGS[key], color: LOCK_TAG_COLOR },
      select: { id: true },
    });
    await this.syncEmitter.emit(tx, [tagEmission(userId, tag.id)]);
    return tag.id;
  }
}
