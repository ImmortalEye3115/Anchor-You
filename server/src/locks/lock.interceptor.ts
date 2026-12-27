import {
  CallHandler,
  ConflictException,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { catchError, map, type Observable, throwError } from 'rxjs';
import type { LockedRequest } from './lock.guard';
import { isOpenIn, type LockAccess } from './locks.service';

interface NoteLike {
  id: string;
  title: string;
  tagIds: string[];
}

const isNote = (value: unknown): value is NoteLike =>
  typeof value === 'object' &&
  value !== null &&
  Array.isArray((value as NoteLike).tagIds) &&
  typeof (value as NoteLike).title === 'string';

/** Leaves the words and pictures of locked notes out of every answer. */
@Injectable()
export class LockInterceptor implements NestInterceptor {
  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    const request = context.switchToHttp().getRequest<LockedRequest>();
    const access = request.lockAccess;
    if (!access) return next.handle();
    const { search } = request.query;
    return next.handle().pipe(
      map((value: unknown) =>
        Array.isArray(value)
          ? value
              .filter(
                (item) =>
                  typeof search !== 'string' ||
                  !search ||
                  mayBeFound(item, search, access),
              )
              .map((item) => cover(item, access))
          : cover(value, access),
      ),
      catchError((error: unknown) =>
        throwError(() => coverConflict(error, access)),
      ),
    );
  }
}

const isLocked = (note: NoteLike, { tagIds }: LockAccess) =>
  !!tagIds.lock && note.tagIds.includes(tagIds.lock);

export function cover(value: unknown, access: LockAccess): unknown {
  if (
    !isNote(value) ||
    !isLocked(value, access) ||
    isOpenIn(access.unlocks, value.id)
  ) {
    return value;
  }
  const { showTitle } = access.tagIds;
  return {
    ...value,
    title: showTitle && value.tagIds.includes(showTitle) ? value.title : '',
    content: null,
    attachmentCount: 0,
    imagePreviewIds: [],
    isWithheld: true,
  };
}

// A search that found a locked note by its text would tell what is in it.
function mayBeFound(
  value: unknown,
  search: string,
  access: LockAccess,
): boolean {
  if (!isNote(value) || !isLocked(value, access)) return true;
  const { searchable } = access.tagIds;
  return (
    !!searchable &&
    value.tagIds.includes(searchable) &&
    value.title.toLowerCase().includes(search.toLowerCase())
  );
}

function coverConflict(error: unknown, access: LockAccess): unknown {
  if (!(error instanceof ConflictException)) return error;
  const response = error.getResponse();
  if (typeof response !== 'object' || !('serverNote' in response)) {
    return error;
  }
  return new ConflictException({
    ...response,
    serverNote: cover(response.serverNote, access),
  });
}
