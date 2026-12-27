import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { ChecklistResetsService } from 'src/notes/services/checklist-resets.service';
import { Actor, createE2EApp, E2EApp } from '../support';

describe('checklist resets', () => {
  // Later than any real clock, so that times of the past don't count.
  const AT = '2090-01-02T09:00';
  const DUE = new Date('2090-01-01T22:00:00Z'); // 9:00 in Sydney
  const DAY_MS = 24 * 60 * 60 * 1000;

  const listOf = (first: string) =>
    JSON.stringify({
      ops: [
        { insert: 'Milk' },
        { insert: '\n', attributes: { list: first } },
        { insert: 'Eggs' },
        { insert: '\n', attributes: { list: 'unchecked', indent: 1 } },
        { insert: 'Done\n' },
      ],
    });
  const TICKED = listOf('checked');
  const CLEAR = listOf('unchecked');

  let ctx: E2EApp;
  let owner: Actor;
  let resets: ChecklistResetsService;

  beforeAll(async () => {
    ctx = await createE2EApp();
    resets = ctx.get(ChecklistResetsService);
  });
  afterAll(async () => {
    await ctx.close();
  });
  beforeEach(async () => {
    await ctx.resetDb();
    owner = await ctx.registerUser();
  });

  const repeating = (id: string, more: Record<string, unknown> = {}) => ({
    type: 'reminder',
    id,
    remindAt: AT,
    recurrence: 'daily',
    resetsChecklist: true,
    timeZone: 'Australia/Sydney',
    ...more,
  });

  it('unticks when due, once, and keeps the ticked version', async () => {
    const note = await owner.notes.create({ title: 'Shop', content: TICKED });
    await owner.sync.push([repeating(note.id)]);
    const caughtUp = await owner.sync.drain();

    expect(await resets.resetDue(new Date(DUE.getTime() - 60_000))).toBe(0);
    expect((await owner.notes.read(note.id)).content).toBe(TICKED);

    expect(await resets.resetDue(DUE)).toBe(1);
    expect(await resets.resetDue(new Date(DUE.getTime() + 60_000))).toBe(0);

    const after = await owner.notes.read(note.id);
    expect(after.content).toBe(CLEAR);
    expect(after.version).toBe(note.version + 1);
    expect(after.reminder).toMatchObject({ remindAt: AT, version: 1 });
    const versions = await ctx.prisma.noteRevision.findMany({
      where: { noteId: note.id },
    });
    expect(versions.map((version) => version.content)).toEqual([TICKED]);
    const feed = await owner.sync.drain({ cursor: caughtUp.cursor });
    expect(
      feed.entries.some(
        (entry) => entry.entityType === 'note' && entry.entityId === note.id,
      ),
    ).toBe(true);
  });

  it('comes round again, and once after several missed times', async () => {
    const note = await owner.notes.create({ title: 'Shop', content: TICKED });
    await owner.sync.push([repeating(note.id)]);
    await resets.resetDue(DUE);

    await ctx.prisma.note.update({
      where: { id: note.id },
      data: { content: TICKED },
    });
    const later = new Date(DUE.getTime() + 3 * DAY_MS + 60_000);
    expect(await resets.resetDue(later)).toBe(1);
    expect((await owner.notes.read(note.id)).content).toBe(CLEAR);
  });

  it('leaves the list alone without the switch', async () => {
    const note = await owner.notes.create({ title: 'Shop', content: TICKED });
    await owner.sync.push([repeating(note.id, { resetsChecklist: false })]);
    expect(await resets.resetDue(DUE)).toBe(0);
    expect((await owner.notes.read(note.id)).content).toBe(TICKED);
  });

  it('resets a shared note for everyone, but not for a viewer', async () => {
    const other = await ctx.registerUser();
    const note = await owner.notes.create({ title: 'Shop', content: TICKED });
    await owner.shares.grant(note.id, other.id, 'viewer');
    await other.sync.push([repeating(note.id)]);
    expect(await resets.resetDue(DUE)).toBe(0);
    expect((await owner.notes.read(note.id)).content).toBe(TICKED);

    await owner.sync.push([repeating(note.id)]);
    expect(await resets.resetDue(new Date(DUE.getTime() + DAY_MS))).toBe(1);
    expect((await other.notes.read(note.id)).content).toBe(CLEAR);
  });

  it('refuses a time zone that does not exist', async () => {
    const note = await owner.notes.create({ title: 'Shop', content: TICKED });
    await expect(
      owner.sync.push([repeating(note.id, { timeZone: 'Mars/Base' })]),
    ).rejects.toThrow();
  });
});
