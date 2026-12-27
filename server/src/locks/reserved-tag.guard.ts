import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import type { LockedRequest } from './lock.guard';
import { LocksService } from './locks.service';

/** Changing or deleting the lock's own tags in a browser would unlock notes. */
@Injectable()
export class ReservedTagGuard implements CanActivate {
  constructor(private readonly locks: LocksService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<LockedRequest>();
    if (!request.user) return true;
    const access = await this.locks.accessOf(request, request.user.id);
    request.lockAccess = access;
    if (
      access &&
      request.method !== 'GET' &&
      Object.values(access.tagIds).includes(String(request.params.id))
    ) {
      throw new ForbiddenException('This tag locks notes');
    }
    return true;
  }
}
