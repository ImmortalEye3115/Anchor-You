import request from 'supertest';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { Actor, bodyOf, createE2EApp, E2EApp, NoteOnWire } from '../support';

const BROWSER = 'Mozilla/5.0 (X11; Linux x86_64) Firefox/150.0';
const PASSWORD = 'password-123';

type ListedNote = NoteOnWire & { isWithheld?: boolean };

/** A browser gets locked notes only once the password was typed. */
describe('locked notes', () => {
  let ctx: E2EApp;
  let owner: Actor;
  let noteId: string;

  beforeAll(async () => {
    ctx = await createE2EApp();
  });

  afterAll(async () => {
    await ctx.close();
  });

  const send = (
    method: 'get' | 'post' | 'patch' | 'put' | 'delete',
    path: string,
    token?: string,
  ) => {
    const call = request(ctx.http)
      [method](path)
      .set(owner.auth)
      .set('User-Agent', BROWSER);
    return token ? call.set('X-Anchor-Unlock', token) : call;
  };

  const unlock = async (id?: string) => {
    const res = await send('post', '/api/auth/verify-password')
      .send({ password: PASSWORD, noteId: id })
      .expect(200);
    return bodyOf<{ unlockToken: string }>(res).unlockToken;
  };

  const lock = (options: object = {}, token?: string) =>
    send('put', '/api/locks', token).send({
      noteIds: [noteId],
      isLocked: true,
      ...options,
    });

  const listed = async (path = '/api/notes') =>
    bodyOf<ListedNote[]>(await send('get', path).expect(200));

  beforeEach(async () => {
    await ctx.resetDb();
    owner = await ctx.registerUser('Owner');
    const note = await owner.notes.create({
      title: 'Bank',
      content: '{"ops":[{"insert":"account 42\\n"}]}',
    });
    noteId = note.id;
    await owner.notes.create({ title: 'Bank holiday', content: 'open' });
    await lock().expect(200);
  });

  it('keeps the words out of every answer', async () => {
    const [covered] = (await listed()).filter((note) => note.id === noteId);
    expect(covered).toMatchObject({
      title: '',
      content: null,
      isWithheld: true,
    });

    for (const res of [
      await send('get', `/api/notes/${noteId}`).expect(200),
      await send('patch', `/api/notes/${noteId}`)
        .send({ isPinned: true })
        .expect(200),
      await send('patch', `/api/notes/${noteId}`)
        .send({ isPinned: false, baseVersion: 99 })
        .expect(409),
      await send('delete', `/api/notes/${noteId}`).expect(200),
      await send('get', '/api/notes/trash').expect(200),
      await send('patch', `/api/notes/${noteId}/restore`).expect(200),
    ]) {
      expect(res.text).not.toContain('Bank"');
      expect(res.text).not.toContain('account 42');
    }
  });

  it('refuses what is inside, and changes to it', async () => {
    await send('get', `/api/notes/${noteId}/attachments`).expect(403);
    await send('get', `/api/notes/${noteId}/revisions`).expect(403);
    await send('get', `/api/notes/${noteId}/shares`).expect(403);
    await send('patch', `/api/notes/${noteId}`)
      .send({ content: 'overwritten' })
      .expect(403);
    await send('patch', `/api/notes/${noteId}`)
      .send({ tagIds: [] })
      .expect(403);
    await send('put', '/api/locks')
      .send({ noteIds: [noteId], isLocked: false })
      .expect(403);
    await lock({ showTitle: true }).expect(403);
    await send('post', '/api/sync').send({ limit: 10 }).expect(403);
  });

  it('refuses to change the tags that lock', async () => {
    const tags = bodyOf<{ id: string }[]>(await send('get', '/api/tags'));
    await send('delete', `/api/tags/${tags[0].id}`).expect(403);
    await send('patch', `/api/tags/${tags[0].id}`)
      .send({ name: 'Plain' })
      .expect(403);
  });

  it('opens the one note the password was typed for', async () => {
    const token = await unlock(noteId);

    const res = await send('get', `/api/notes/${noteId}`, token).expect(200);
    expect(bodyOf<ListedNote>(res)).toMatchObject({ title: 'Bank' });
    await send('get', `/api/notes/${noteId}/attachments`, token).expect(200);
    await send('patch', `/api/notes/${noteId}`, token)
      .send({ content: 'edited' })
      .expect(200);

    const other = await unlock('another-note');
    await send('get', `/api/notes/${noteId}/revisions`, other).expect(403);
  });

  it('signs nobody in with an unlock token', async () => {
    const token = await unlock();
    for (const path of ['/api/notes', '/api/auth/me']) {
      const res = await request(ctx.http)
        .get(path)
        .set('Authorization', `Bearer ${token}`);
      expect(res.status).toBe(401);
    }
  });

  it('refuses a token of someone else', async () => {
    const stranger = await ctx.registerUser('Stranger');
    const res = await stranger.http
      .post('/api/auth/verify-password')
      .send({ password: PASSWORD, noteId })
      .expect(200);
    const { unlockToken } = bodyOf<{ unlockToken: string }>(res);
    await send('get', `/api/notes/${noteId}/revisions`, unlockToken).expect(
      403,
    );
  });

  it('shows and finds the title only as the note allows', async () => {
    expect(await listed('/api/notes?search=bank')).toHaveLength(1);

    const token = await unlock(noteId);
    await lock({ showTitle: true, isSearchable: true }, token).expect(200);

    const found = await listed('/api/notes?search=bank');
    expect(found).toHaveLength(2);
    expect(found.find((note) => note.id === noteId)).toMatchObject({
      title: 'Bank',
      content: null,
    });
    expect(await listed('/api/notes?search=account')).toHaveLength(0);
  });

  it('finds a title it does not show', async () => {
    const find = async (term: string) =>
      bodyOf<{ noteIds: string[] }>(
        await send('get', `/api/locks/search?q=${term}`).expect(200),
      ).noteIds;
    expect(await find('bank')).toEqual([]);

    await lock({ isSearchable: true }, await unlock(noteId)).expect(200);
    expect(await find('BANK')).toEqual([noteId]);
    expect(await find('account')).toEqual([]);
    const note = (await listed()).find(({ id }) => id === noteId);
    expect(note?.title).toBe('');
  });

  it('undoes a lock without asking again', async () => {
    const note = await owner.notes.create({ title: 'Fresh' });
    const res = await send('put', '/api/locks')
      .send({ noteIds: [note.id], isLocked: true })
      .expect(200);
    const { unlockTokens } = bodyOf<{ unlockTokens: Record<string, string> }>(
      res,
    );
    await send('put', '/api/locks', unlockTokens[note.id])
      .send({ noteIds: [note.id], isLocked: false })
      .expect(200);
    await send('get', `/api/notes/${note.id}/attachments`).expect(200);
  });

  it('leaves locked notes out of an export until the password', async () => {
    const zip = async (token?: string) => {
      const res = await send('get', '/api/export', token)
        .buffer(true)
        .parse((stream, done) => {
          const chunks: Buffer[] = [];
          stream.on('data', (chunk: Buffer) => chunks.push(chunk));
          stream.on('end', () => done(null, Buffer.concat(chunks)));
        })
        .expect(200);
      return (res.body as Buffer).length;
    };
    expect(await zip(await unlock())).toBeGreaterThan(await zip());
  });

  it('keeps the API token behind the password', async () => {
    await send('post', '/api/auth/api-token/regenerate').expect(403);
    const token = await unlock();
    await send('post', '/api/auth/api-token/regenerate', token).expect(200);

    const hidden = await send('get', '/api/auth/api-token').expect(200);
    expect(hidden.body).toEqual({ apiToken: null, isWithheld: true });
    const shown = await send('get', '/api/auth/api-token', token).expect(200);
    expect(bodyOf<{ apiToken: string }>(shown).apiToken).toBeTruthy();

    const opened = await unlock(noteId);
    await send('post', '/api/auth/api-token/regenerate', opened).expect(403);
  });

  it('gives the mobile apps everything, as before', async () => {
    const res = await owner.http.get(`/api/notes/${noteId}`).expect(200);
    expect(bodyOf<ListedNote>(res)).toMatchObject({ title: 'Bank' });
    await owner.http.get(`/api/notes/${noteId}/revisions`).expect(200);
    await owner.http.post('/api/sync').send({ limit: 10 }).expect(200);
  });

  it('keeps the choices for new locks with the account', async () => {
    const before = await send('get', '/api/preferences').expect(200);
    expect(before.body).toMatchObject({
      lockShowsTitle: false,
      lockIsSearchable: false,
    });
    await send('patch', '/api/preferences')
      .send({ lockShowsTitle: true })
      .expect(200);
    const after = await owner.http.get('/api/preferences').expect(200);
    expect(after.body).toMatchObject({
      lockShowsTitle: true,
      lockIsSearchable: false,
    });
  });
});
