import request from 'supertest';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { Actor, bodyOf, createE2EApp, E2EApp } from '../support';

const BROWSER = 'Mozilla/5.0 (X11; Linux x86_64) Firefox/150.0';
const PASSWORD = 'password-123';

interface Status {
  isSet: boolean;
  isFallback: boolean;
  wasOffered: boolean;
  proof: string | null;
}

describe('the PIN for locked notes', () => {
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
    method: 'get' | 'post' | 'patch' | 'put',
    path: string,
    {
      token,
      auth = owner.auth,
    }: { token?: string; auth?: Record<string, string> } = {},
  ) => {
    const call = request(ctx.http)
      [method](path)
      .set(auth)
      .set('User-Agent', BROWSER);
    return token ? call.set('X-Anchor-Unlock', token) : call;
  };

  const status = async (auth?: Record<string, string>) =>
    bodyOf<Status>(await send('get', '/api/notes-pin', { auth }).expect(200));

  const setPin = (body: object) => send('put', '/api/notes-pin').send(body);

  const verify = (pin: string, id?: string) =>
    send('post', '/api/notes-pin/verify').send({ pin, noteId: id });

  const tokenFor = async (pin: string, id?: string) =>
    bodyOf<{ unlockToken: string }>(await verify(pin, id).expect(200))
      .unlockToken;

  const isWithheld = async (token?: string) => {
    const res = await send('get', `/api/notes/${noteId}`, { token });
    return !!bodyOf<{ isWithheld?: boolean }>(res).isWithheld;
  };

  /** As if the account came from a sign-in provider, and a while ago. */
  const withoutPassword = async () => {
    await ctx.prisma.user.update({
      where: { id: owner.id },
      data: { password: null },
    });
  };

  const renewSession = async () => {
    const res = await request(ctx.http)
      .post('/api/auth/login')
      .send({ email: owner.email, password: PASSWORD });
    const { refresh_token } = bodyOf<{ refresh_token: string }>(res);
    const renewed = await request(ctx.http)
      .post('/api/auth/refresh')
      .send({ refresh_token });
    const { access_token } = bodyOf<{ access_token: string }>(renewed);
    return { Authorization: `Bearer ${access_token}` };
  };

  beforeEach(async () => {
    await ctx.resetDb();
    owner = await ctx.registerUser('Owner');
    noteId = (await owner.notes.create({ title: 'Bank', content: '{}' })).id;
    await send('put', '/api/locks')
      .send({ noteIds: [noteId], isLocked: true })
      .expect(200);
  });

  it('takes the password to set, and then opens the notes alone', async () => {
    expect(await status()).toEqual({
      isSet: false,
      isFallback: false,
      wasOffered: false,
      proof: 'password',
    });
    await setPin({ pin: '1234' }).expect(403);
    await setPin({ pin: '1234', password: 'nope' }).expect(403);
    await setPin({ pin: '123', password: PASSWORD }).expect(400);
    await setPin({ pin: 'abcd', password: PASSWORD }).expect(400);
    await setPin({ pin: '1234', password: PASSWORD }).expect(200);
    expect(await status()).toMatchObject({ isSet: true, isFallback: true });

    await verify('4321').expect(403);
    expect(await isWithheld()).toBe(true);
    expect(await isWithheld(await tokenFor('1234', noteId))).toBe(false);
    const all = await tokenFor('1234');
    expect(await isWithheld(all)).toBe(false);
    // The API token and the export stay behind the password.
    await send('post', '/api/auth/api-token/regenerate', { token: all }).expect(
      403,
    );
  });

  it('is off when the person prefers the password, or removes it', async () => {
    await setPin({ pin: '1234', password: PASSWORD }).expect(200);
    await send('patch', '/api/notes-pin')
      .send({ isFallback: false })
      .expect(200);
    await verify('1234').expect(409);
    await send('patch', '/api/notes-pin').send({ isFallback: true });
    await verify('1234').expect(200);

    await send('post', '/api/notes-pin/remove').send({}).expect(403);
    await send('post', '/api/notes-pin/remove')
      .send({ password: PASSWORD })
      .expect(200);
    expect(await status()).toMatchObject({ isSet: false, isFallback: false });
    await verify('1234').expect(409);
  });

  it('makes a person wait after five wrong ones, however they send them', async () => {
    await setPin({ pin: '1234', password: PASSWORD }).expect(200);
    const answers = await Promise.all(
      Array.from({ length: 8 }, () => verify('0000')),
    );
    const codes = answers.map((res) => res.status);
    expect(codes.filter((code) => code === 403)).toHaveLength(4);
    expect(codes.filter((code) => code === 429)).toHaveLength(4);
    const res = await verify('1234').expect(429);
    const { retryAfter } = bodyOf<{ retryAfter: number }>(res);
    expect(retryAfter).toBeGreaterThan(20);
    expect(retryAfter).toBeLessThanOrEqual(30);
  });

  it('stands in for the password of an account without one', async () => {
    const auth = await renewSession();
    await withoutPassword();
    // Whoever sits at an open browser can't make their own way in.
    expect(await status(auth)).toMatchObject({ proof: 'signIn' });
    await send('put', '/api/notes-pin', { auth })
      .send({ pin: '1234' })
      .expect(409);

    // Signing in again does.
    expect(await status()).toMatchObject({ proof: null });
    await setPin({ pin: '1234' }).expect(200);
    await send('post', '/api/auth/api-token/regenerate').expect(403);
    await send('post', '/api/auth/api-token/regenerate', {
      token: await tokenFor('1234'),
    }).expect(200);
    expect(await status(auth)).toMatchObject({ proof: 'pin' });
    await send('put', '/api/notes-pin', { auth })
      .send({ pin: '5678', currentPin: '0000' })
      .expect(403);
    await send('put', '/api/notes-pin', { auth })
      .send({ pin: '5678', currentPin: '1234' })
      .expect(200);
    await send('post', '/api/notes-pin/remove')
      .send({ currentPin: '5678' })
      .expect(409);
  });
});
