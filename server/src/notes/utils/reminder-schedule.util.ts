import { ReminderRecurrence } from 'src/generated/prisma/enums';

/** The local wall clock of a moment, "YYYY-MM-DDTHH:mm", as reminders hold it. */
export function wallClockIn(timeZone: string, date = new Date()): string {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone,
    hourCycle: 'h23',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
  }).formatToParts(date);
  const of = (type: Intl.DateTimeFormatPartTypes) =>
    parts.find((part) => part.type === type)?.value ?? '';
  const year = of('year').padStart(4, '0');
  return `${year}-${of('month')}-${of('day')}T${of('hour')}:${of('minute')}`;
}

const DAY_MS = 24 * 60 * 60 * 1000;

// Wall clocks are counted as if they were UTC, which has no clock changes.
const read = (wallClock: string) => new Date(`${wallClock}:00Z`);
const write = (date: Date) => date.toISOString().slice(0, 16);

/**
 * The latest time a reminder was due, up to and including `now`; null before
 * its first. Months step as the apps do it, stopping at the end of short ones.
 */
export function lastOccurrence(
  remindAt: string,
  recurrence: ReminderRecurrence,
  now: string,
): string | null {
  if (remindAt > now) return null;
  const first = read(remindAt);
  const until = read(now);

  const daily = (step: number) => {
    const passed = Math.floor((until.getTime() - first.getTime()) / DAY_MS);
    const days = Math.floor(passed / step) * step;
    return write(new Date(first.getTime() + days * DAY_MS));
  };
  const monthly = (step: number) => {
    const at = (months: number) => {
      const month = first.getUTCMonth() + months;
      const lastDay = new Date(
        Date.UTC(first.getUTCFullYear(), month + 1, 0),
      ).getUTCDate();
      return new Date(
        Date.UTC(
          first.getUTCFullYear(),
          month,
          Math.min(first.getUTCDate(), lastDay),
          first.getUTCHours(),
          first.getUTCMinutes(),
        ),
      );
    };
    const passed =
      (until.getUTCFullYear() - first.getUTCFullYear()) * 12 +
      until.getUTCMonth() -
      first.getUTCMonth();
    const months = Math.floor(passed / step) * step;
    return write(at(months) <= until ? at(months) : at(months - step));
  };

  switch (recurrence) {
    case ReminderRecurrence.daily:
      return daily(1);
    case ReminderRecurrence.weekly:
      return daily(7);
    case ReminderRecurrence.monthly:
      return monthly(1);
    case ReminderRecurrence.yearly:
      return monthly(12);
    default:
      return remindAt;
  }
}

interface StoredReminder {
  remindAt: string;
  recurrence: ReminderRecurrence;
  resetsChecklist?: boolean;
  timeZone?: string | null;
}

interface SentReminder {
  remindAt: string;
  recurrence?: ReminderRecurrence;
  /** Older apps leave these out; what is stored then stays. */
  resetsChecklist?: boolean;
  timeZone?: string;
}

/** What to store for a reminder that was sent; null when nothing changes. */
export function reminderWrite(
  prior: StoredReminder | null,
  sent: SentReminder,
) {
  const { remindAt } = sent;
  const recurrence = sent.recurrence ?? ReminderRecurrence.none;
  const timeZone = sent.timeZone ?? prior?.timeZone ?? null;
  const resetsChecklist =
    recurrence !== ReminderRecurrence.none &&
    timeZone !== null &&
    (sent.resetsChecklist ?? prior?.resetsChecklist ?? false);
  if (
    prior &&
    prior.remindAt === remindAt &&
    prior.recurrence === recurrence &&
    (prior.resetsChecklist ?? false) === resetsChecklist &&
    (!resetsChecklist || prior.timeZone === timeZone)
  ) {
    return null;
  }
  return {
    remindAt,
    recurrence,
    resetsChecklist,
    timeZone: resetsChecklist ? timeZone : null,
    // Times that passed before now don't untick anything.
    resetThrough: resetsChecklist && timeZone ? wallClockIn(timeZone) : null,
  };
}
