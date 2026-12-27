import { Injectable, Logger } from '@nestjs/common';
import {
  NoteSharePermission,
  NoteState,
  ReminderRecurrence,
} from 'src/generated/prisma/enums';
import type { NoteReminder } from 'src/generated/prisma/client';
import { PrismaService } from '../../prisma/prisma.service';
import { NoteRevisionsService } from '../../sync/note-revisions.service';
import {
  SyncEmitterService,
  noteEmissions,
} from '../../sync/sync-emitter.service';
import { lastOccurrence, wallClockIn } from '../utils/reminder-schedule.util';
import { uncheckItems } from '../utils/uncheck-items.util';
import { NoteAccessService } from './note-access.service';

/** Unticks the checklists of repeating reminders as they come due. */
@Injectable()
export class ChecklistResetsService {
  private readonly logger = new Logger(ChecklistResetsService.name);

  constructor(
    private prisma: PrismaService,
    private noteAccess: NoteAccessService,
    private noteRevisions: NoteRevisionsService,
    private syncEmitter: SyncEmitterService,
  ) {}

  /** Several missed times, as after the server was off, make one reset. */
  async resetDue(now = new Date()): Promise<number> {
    const reminders = await this.prisma.noteReminder.findMany({
      where: {
        resetsChecklist: true,
        recurrence: { not: ReminderRecurrence.none },
        timeZone: { not: null },
      },
    });
    let count = 0;
    for (const reminder of reminders) {
      try {
        if (await this.reset(reminder, now)) count++;
      } catch (error) {
        this.logger.error(
          `Failed to reset the checklist of note ${reminder.noteId}`,
          error instanceof Error ? error.stack : String(error),
        );
      }
    }
    return count;
  }

  private async reset(reminder: NoteReminder, now: Date): Promise<boolean> {
    const { userId, noteId, remindAt, recurrence, resetThrough } = reminder;
    const clock = wallClockIn(reminder.timeZone!, now);
    const due = lastOccurrence(remindAt, recurrence, clock);
    if (!due || (resetThrough && due <= resetThrough)) return false;

    const access = await this.noteAccess.hasNoteAccess(
      userId,
      noteId,
      NoteSharePermission.editor,
    );
    return this.prisma.$transaction(async (tx) => {
      // Claims this time; a reminder changed in the meantime waits for its next.
      const claimed = await tx.noteReminder.updateMany({
        where: { userId, noteId, version: reminder.version, resetThrough },
        data: { resetThrough: due },
      });
      if (claimed.count !== 1 || !access.hasAccess) return false;

      const prior = await tx.note.findUnique({ where: { id: noteId } });
      if (prior?.state !== NoteState.active) return false;
      const content = uncheckItems(prior.content);
      if (content === null) return false;

      const updated = await tx.note.updateMany({
        where: { id: noteId, version: prior.version },
        data: { content, version: { increment: 1 } },
      });
      // Thrown, the claim is undone and the next minute tries again.
      if (updated.count !== 1) throw new Error('The note changed meanwhile');
      await this.noteRevisions.recordEdit(tx, prior, userId, {
        collapse: false,
      });
      const recipients = await this.syncEmitter.noteRecipients(tx, noteId);
      await this.syncEmitter.emit(tx, noteEmissions(recipients, noteId));
      return true;
    });
  }
}
