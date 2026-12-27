import { randomUUID } from 'node:crypto';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import {
  Actor,
  AttachmentOnWire,
  bodyOf,
  createE2EApp,
  E2EApp,
} from '../support';

describe('note attachments', () => {
  let ctx: E2EApp;
  let owner: Actor;

  beforeAll(async () => {
    ctx = await createE2EApp();
  });

  afterAll(async () => {
    await ctx.close();
  });

  beforeEach(async () => {
    await ctx.resetDb();
    owner = await ctx.registerUser('Owner');
  });

  it('keeps the id the app gave a file, also when it is sent twice', async () => {
    const note = await owner.notes.create({ title: 'Trip' });
    const id = randomUUID();
    for (let i = 0; i < 2; i++) {
      const res = await owner.attachments
        .uploadRequest(note.id)
        .field('id', id)
        .expect(201);
      expect(bodyOf<AttachmentOnWire>(res).id).toBe(id);
    }
    const files = await owner.attachments.list(note.id);
    expect(files.map((file) => file.id)).toEqual([id]);
  });

  it('gives a file an id when the app sends none, or no real one', async () => {
    const note = await owner.notes.create({ title: 'Trip' });
    const res = await owner.attachments
      .uploadRequest(note.id)
      .field('id', '../x')
      .expect(201);
    expect(bodyOf<AttachmentOnWire>(res).id).toMatch(/^[0-9a-f-]{36}$/);
    await owner.attachments.upload(note.id);
    expect(await owner.attachments.list(note.id)).toHaveLength(2);
  });
});
