import { Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import type { Request } from 'express';

export const UNLOCK_HEADER = 'x-anchor-unlock';

// The page forgets its token when the notes lock; this only bounds a token
// that got away.
const NOTE_UNLOCK_TTL = '24h';
const ACCOUNT_UNLOCK_TTL = '5m';

const TOKEN_USE = 'unlock';

interface UnlockPayload {
  // Not `sub`: a token with one would sign its holder in.
  user: string;
  use: typeof TOKEN_USE;
  /** Absent: everything of the account. */
  note?: string;
}

/** What the passwords typed on this page have opened. */
export interface Unlocks {
  isAccountOpen: boolean;
  noteIds: ReadonlySet<string>;
}

/**
 * Whether a web browser sent the request. Pages can't change the browser's
 * name, and the mobile apps and scripts don't use one like it.
 */
export function isBrowserRequest(request: Request): boolean {
  return (
    request.headers['sec-fetch-mode'] !== undefined ||
    !!request.headers['user-agent']?.startsWith('Mozilla/')
  );
}

@Injectable()
export class UnlockTokenService {
  constructor(private readonly jwtService: JwtService) {}

  forNote(userId: string, noteId: string): string {
    return this.sign({ user: userId, use: TOKEN_USE, note: noteId });
  }

  forAccount(userId: string): string {
    return this.sign({ user: userId, use: TOKEN_USE });
  }

  read(request: Request, userId: string): Unlocks {
    const header = request.headers[UNLOCK_HEADER];
    const noteIds = new Set<string>();
    let isAccountOpen = false;
    for (const token of [header].flat().join(',').split(',')) {
      const payload = this.verify(token.trim());
      if (payload?.use !== TOKEN_USE || payload.user !== userId) continue;
      if (payload.note) noteIds.add(payload.note);
      else isAccountOpen = true;
    }
    return { isAccountOpen, noteIds };
  }

  private sign(payload: UnlockPayload): string {
    return this.jwtService.sign(payload, {
      expiresIn: payload.note ? NOTE_UNLOCK_TTL : ACCOUNT_UNLOCK_TTL,
    });
  }

  private verify(token: string): UnlockPayload | null {
    if (!token) return null;
    try {
      return this.jwtService.verify<UnlockPayload>(token);
    } catch {
      return null;
    }
  }
}
