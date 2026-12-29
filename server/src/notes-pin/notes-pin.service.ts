import {
  ConflictException,
  ForbiddenException,
  HttpException,
  HttpStatus,
  Injectable,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcrypt';
import type { Request } from 'express';
import { BCRYPT_SALT_ROUNDS } from '../auth/constants/auth.constants';
import { UnlockTokenService } from '../auth/unlock-token.service';
import type { Prisma } from '../generated/prisma/client';
import { LOCK_TAGS } from '../locks/locks.constants';
import { PrismaService } from '../prisma/prisma.service';
import type {
  RemoveNotesPinDto,
  SetNotesPinDto,
  UpdateNotesPinDto,
  VerifyNotesPinDto,
} from './dto/notes-pin.dto';
import {
  notesPinKey,
  readNotesPin,
  type StoredNotesPin,
  waitAfter,
} from './notes-pin.constants';

const JUST_SIGNED_IN_MS = 10 * 60 * 1000;

/** What a person has to give before their PIN is set anew. */
export type PinProof = 'password' | 'pin' | 'signIn' | null;

export interface NotesPinStatus {
  isSet: boolean;
  isFallback: boolean;
  wasOffered: boolean;
  proof: PinProof;
}

type Answer = { isRight: boolean; wait: number };

/** A PIN for locked notes alone, for where the system has no lock to ask. */
@Injectable()
export class NotesPinService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwtService: JwtService,
    private readonly unlockTokens: UnlockTokenService,
  ) {}

  async status(request: Request, userId: string): Promise<NotesPinStatus> {
    const [stored, password] = await Promise.all([
      this.find(userId),
      this.passwordOf(userId),
    ]);
    return {
      isSet: !!stored.hash,
      isFallback: stored.isFallback && !!stored.hash,
      wasOffered: stored.wasOffered,
      proof: await this.proofFor(request, userId, stored, password),
    };
  }

  async set(request: Request, userId: string, dto: SetNotesPinDto) {
    await this.prove(request, userId, dto);
    const hash = await bcrypt.hash(dto.pin, BCRYPT_SALT_ROUNDS);
    await this.change(userId, (stored) => ({
      hash,
      isFallback: stored.hash ? stored.isFallback : true,
      wasOffered: true,
      failures: 0,
      waitUntil: 0,
    }));
    return this.status(request, userId);
  }

  async remove(request: Request, userId: string, dto: RemoveNotesPinDto) {
    // Nothing else opens the notes of an account without a password.
    if (!(await this.passwordOf(userId)))
      throw new ConflictException('This account needs its PIN');
    await this.prove(request, userId, dto);
    await this.change(userId, () => ({
      hash: null,
      isFallback: false,
      failures: 0,
      waitUntil: 0,
    }));
    return this.status(request, userId);
  }

  async update(request: Request, userId: string, dto: UpdateNotesPinDto) {
    await this.change(userId, (stored) => ({
      isFallback: dto.isFallback ?? stored.isFallback,
      wasOffered: dto.wasOffered ?? stored.wasOffered,
    }));
    return this.status(request, userId);
  }

  async verify(userId: string, { pin, noteId }: VerifyNotesPinDto) {
    const [stored, password] = await Promise.all([
      this.find(userId),
      this.passwordOf(userId),
    ]);
    // Another device removed it or went back to the password.
    if (!stored.hash || (password && !stored.isFallback))
      throw new ConflictException('The PIN is not in use');
    await this.check(userId, pin);
    if (noteId)
      return { unlockToken: this.unlockTokens.forNote(userId, noteId) };
    // The PIN stands in for a password that the account doesn't have.
    return {
      unlockToken: password
        ? this.unlockTokens.forAllNotes(userId)
        : this.unlockTokens.forAccount(userId),
    };
  }

  private async proofFor(
    request: Request,
    userId: string,
    stored: StoredNotesPin,
    password: string | null,
  ): Promise<PinProof> {
    if (password) return 'password';
    if (this.hasJustSignedIn(request)) return null;
    if (stored.hash) return 'pin';
    const locked = await this.prisma.note.findFirst({
      where: { userId, tags: { some: { userId, name: LOCK_TAGS.lock } } },
      select: { id: true },
    });
    return locked ? 'signIn' : null;
  }

  private async prove(
    request: Request,
    userId: string,
    { password: typed, currentPin }: SetNotesPinDto | RemoveNotesPinDto,
  ): Promise<void> {
    const [stored, password] = await Promise.all([
      this.find(userId),
      this.passwordOf(userId),
    ]);
    const proof = await this.proofFor(request, userId, stored, password);
    if (proof === 'password') {
      if (!typed || !password || !(await bcrypt.compare(typed, password)))
        throw new ForbiddenException('Current password is incorrect');
    } else if (proof === 'pin') {
      await this.check(userId, currentPin ?? '');
    } else if (proof === 'signIn') {
      throw new ConflictException('Sign in again first');
    }
  }

  /** Counts wrong ones, one request at a time, so none slips by. */
  private async check(userId: string, pin: string): Promise<void> {
    const answer = await this.prisma.$transaction<Answer>(async (tx) => {
      const stored = await this.lockRow(tx, userId);
      const now = Date.now();
      if (stored.waitUntil > now)
        return { isRight: false, wait: stored.waitUntil - now };
      const isRight = !!stored.hash && (await bcrypt.compare(pin, stored.hash));
      if (isRight && !stored.failures) return { isRight, wait: 0 };
      const failures = isRight ? 0 : stored.failures + 1;
      const wait = waitAfter(failures) * 1000;
      await this.write(tx, userId, {
        ...stored,
        failures,
        waitUntil: wait ? now + wait : 0,
      });
      return { isRight, wait };
    });
    if (answer.isRight) return;
    if (!answer.wait) throw new ForbiddenException('PIN incorrect');
    throw new HttpException(
      {
        message: 'Too many attempts',
        retryAfter: Math.ceil(answer.wait / 1000),
      },
      HttpStatus.TOO_MANY_REQUESTS,
    );
  }

  private hasJustSignedIn(request: Request): boolean {
    const token = request.headers.authorization?.replace(/^Bearer /i, '');
    // The guard has checked it already.
    const payload = this.jwtService.decode<{ signedInAt?: number } | null>(
      token ?? '',
    );
    return Date.now() - (payload?.signedInAt ?? 0) < JUST_SIGNED_IN_MS;
  }

  private async passwordOf(userId: string): Promise<string | null> {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { password: true },
    });
    return user?.password ?? null;
  }

  private async find(userId: string): Promise<StoredNotesPin> {
    const row = await this.prisma.settings.findUnique({
      where: { key: notesPinKey(userId) },
    });
    return readNotesPin(row?.value);
  }

  private async change(
    userId: string,
    changesOf: (stored: StoredNotesPin) => Partial<StoredNotesPin>,
  ): Promise<void> {
    await this.prisma.$transaction(async (tx) => {
      const stored = await this.lockRow(tx, userId);
      await this.write(tx, userId, { ...stored, ...changesOf(stored) });
    });
  }

  /** Reads the row and keeps others from it until the transaction ends. */
  private async lockRow(
    tx: Prisma.TransactionClient,
    userId: string,
  ): Promise<StoredNotesPin> {
    const rows = await tx.$queryRaw<{ value: string }[]>`
      SELECT "value" FROM "Settings"
      WHERE "key" = ${notesPinKey(userId)} FOR UPDATE`;
    return readNotesPin(rows[0]?.value);
  }

  private async write(
    tx: Prisma.TransactionClient,
    userId: string,
    stored: StoredNotesPin,
  ): Promise<void> {
    const key = notesPinKey(userId);
    const value = JSON.stringify(stored);
    await tx.settings.upsert({
      where: { key },
      update: { value },
      create: { key, value },
    });
  }
}
