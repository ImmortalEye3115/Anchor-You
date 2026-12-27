import { describe, expect, it } from 'vitest';
import {
  lastOccurrence,
  reminderWrite,
  wallClockIn,
} from './reminder-schedule.util';

describe('wallClockIn', () => {
  it('reads a moment on the clock of a time zone', () => {
    const moment = new Date('2026-12-28T00:05:00Z');
    expect(wallClockIn('UTC', moment)).toBe('2026-12-28T00:05');
    expect(wallClockIn('Australia/Sydney', moment)).toBe('2026-12-28T11:05');
    expect(wallClockIn('America/New_York', moment)).toBe('2026-12-27T19:05');
  });
});

describe('lastOccurrence', () => {
  it.each([
    ['daily', '2026-12-28T08:59', '2026-12-27T09:00'],
    ['daily', '2026-12-28T09:00', '2026-12-28T09:00'],
    ['weekly', '2026-12-28T10:00', '2026-12-25T09:00'],
    ['monthly', '2026-12-28T10:00', '2026-12-04T09:00'],
    ['yearly', '2028-09-04T08:00', '2027-09-04T09:00'],
    ['none', '2026-12-28T10:00', '2026-09-04T09:00'],
  ] as const)('%s at %s was last due %s', (recurrence, now, due) => {
    expect(lastOccurrence('2026-09-04T09:00', recurrence, now)).toBe(due);
  });

  it('is null before the first time', () => {
    expect(
      lastOccurrence('2026-09-04T09:00', 'daily', '2026-09-04T08:59'),
    ).toBeNull();
  });

  it('stops at the end of short months without losing the day', () => {
    const at = '2026-01-31T09:00';
    expect(lastOccurrence(at, 'monthly', '2026-03-01T00:00')).toBe(
      '2026-02-28T09:00',
    );
    expect(lastOccurrence(at, 'monthly', '2026-03-31T09:00')).toBe(
      '2026-03-31T09:00',
    );
    expect(
      lastOccurrence('2028-02-29T09:00', 'yearly', '2029-03-01T00:00'),
    ).toBe('2029-02-28T09:00');
  });
});

describe('reminderWrite', () => {
  const stored = {
    remindAt: '2026-09-04T09:00',
    recurrence: 'weekly' as const,
    resetsChecklist: true,
    timeZone: 'Europe/London',
  };

  it('keeps the resets when an older app moves the reminder', () => {
    expect(
      reminderWrite(stored, {
        remindAt: '2026-09-05T09:00',
        recurrence: 'weekly',
      }),
    ).toMatchObject({ resetsChecklist: true, timeZone: 'Europe/London' });
  });

  it('writes nothing when nothing changes', () => {
    expect(
      reminderWrite(stored, {
        remindAt: '2026-09-04T09:00',
        recurrence: 'weekly',
      }),
    ).toBeNull();
  });

  it('drops the resets with the repeat, and has none without a time zone', () => {
    const none = { resetsChecklist: false, timeZone: null, resetThrough: null };
    expect(
      reminderWrite(stored, { remindAt: '2026-09-04T09:00' }),
    ).toMatchObject(none);
    expect(
      reminderWrite(null, {
        remindAt: '2026-09-04T09:00',
        recurrence: 'daily',
        resetsChecklist: true,
      }),
    ).toMatchObject(none);
  });
});
