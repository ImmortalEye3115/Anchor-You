import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { AuthenticatedRequest } from '../auth/authenticated-request';
import { isOpenIn, type LockAccess, LocksService } from './locks.service';

const NEEDS_UNLOCK = 'needsUnlock';

/** For what is inside a note: a locked one has to be unlocked first. */
export const NeedsUnlock = () => SetMetadata(NEEDS_UNLOCK, true);

export interface LockedRequest extends AuthenticatedRequest {
  lockAccess?: LockAccess | null;
}

/** What may change on a note that is still locked. */
const FIELDS_OUTSIDE = new Set([
  'isPinned',
  'isArchived',
  'reminder',
  'tagIds',
  'baseVersion',
]);

const stringsIn = (value: unknown): string[] =>
  Array.isArray(value)
    ? value.filter((item): item is string => typeof item === 'string')
    : [];

/** Keeps a browser out of locked notes until the password was typed. */
@Injectable()
export class LockGuard implements CanActivate {
  constructor(
    private readonly locks: LocksService,
    private readonly reflector: Reflector,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<LockedRequest>();
    if (!request.user) return true;
    const access = await this.locks.accessOf(request, request.user.id);
    request.lockAccess = access;
    if (!access) return true;

    const body = (request.body ?? {}) as Record<string, unknown>;
    const noteId = request.params.noteId ?? request.params.id;
    if (typeof noteId !== 'string') {
      return this.checkBulkTags(access, body);
    }
    if (isOpenIn(access.unlocks, noteId)) return true;
    const attached = await this.locks.tagIdsOn(access.tagIds, noteId);
    if (!attached.has(access.tagIds.lock!)) return true;

    const needsUnlock = this.reflector.getAllAndOverride<boolean | undefined>(
      NEEDS_UNLOCK,
      [context.getHandler(), context.getClass()],
    );
    const isInside = Object.keys(body).some(
      (field) => body[field] !== undefined && !FIELDS_OUTSIDE.has(field),
    );
    if (
      needsUnlock ||
      isInside ||
      (body.tagIds !== undefined &&
        !this.keepsLock(access, attached, stringsIn(body.tagIds)))
    ) {
      throw new ForbiddenException('Unlock the note first');
    }
    return true;
  }

  private keepsLock(
    access: LockAccess,
    attached: ReadonlySet<string>,
    tagIds: string[],
  ): boolean {
    return Object.values(access.tagIds).every(
      (id) => attached.has(id) === tagIds.includes(id),
    );
  }

  // Adding "show title" to a locked note would tell its title.
  private async checkBulkTags(
    access: LockAccess,
    body: Record<string, unknown>,
  ): Promise<boolean> {
    const lockTagIds = Object.values(access.tagIds);
    if (!stringsIn(body.tagIds).some((id) => lockTagIds.includes(id))) {
      return true;
    }
    const locked = await this.locks.lockedAmong(
      access.tagIds,
      stringsIn(body.noteIds),
    );
    if (locked.some((id) => !isOpenIn(access.unlocks, id))) {
      throw new ForbiddenException('Unlock the note first');
    }
    return true;
  }
}
