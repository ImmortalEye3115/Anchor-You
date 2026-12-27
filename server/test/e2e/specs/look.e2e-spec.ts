import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { Actor, bodyOf, createE2EApp, E2EApp } from '../support';

interface Preferences {
  themeColor: string | null;
  themeRevision: number;
  font: string | null;
  fontRevision: number;
}

interface Font {
  id: string;
  name: string;
  files: { id: string; weight: number; isItalic: boolean }[];
}

/** The smallest file with the tables a font is recognized by. */
function fakeFont(family: string, weight = 400, isItalic = false): Buffer {
  const text = Buffer.from(family, 'utf16le').swap16();
  const name = Buffer.alloc(18 + text.length);
  name.writeUInt16BE(1, 2);
  name.writeUInt16BE(18, 4);
  [3, 1, 0x409, 1, text.length, 0].forEach((value, i) =>
    name.writeUInt16BE(value, 6 + i * 2),
  );
  text.copy(name, 18);
  const os2 = Buffer.alloc(78);
  os2.writeUInt16BE(weight, 4);
  os2.writeUInt16BE(isItalic ? 1 : 0, 62);
  const tables: [string, Buffer][] = [
    ['OS/2', os2],
    ['cmap', Buffer.alloc(4)],
    ['head', Buffer.alloc(54)],
    ['name', name],
  ];
  const header = Buffer.alloc(12 + tables.length * 16);
  header.writeUInt32BE(0x00010000, 0);
  header.writeUInt16BE(tables.length, 4);
  let offset = header.length;
  tables.forEach(([tag, data], i) => {
    const at = 12 + i * 16;
    header.write(tag, at, 'latin1');
    header.writeUInt32BE(offset, at + 8);
    header.writeUInt32BE(data.length, at + 12);
    offset += data.length;
  });
  return Buffer.concat([header, ...tables.map(([, data]) => data)]);
}

describe('theme colors and fonts', () => {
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

  const read = async () =>
    bodyOf<Preferences>(await owner.http.get('/api/preferences').expect(200));

  const change = async (changes: object) =>
    bodyOf<Preferences>(
      await owner.http.patch('/api/preferences').send(changes).expect(200),
    );

  const upload = async (...files: Buffer[]) => {
    let call = owner.http.post('/api/fonts');
    files.forEach((file, i) => {
      call = call.attach('files', file, `font-${i}.ttf`);
    });
    return bodyOf<Font>(await call.expect(201));
  };

  it('keeps a default color, and takes it back with its revision', async () => {
    const first = await change({ themeColor: '#386A20' });
    expect(first.themeRevision).toBeGreaterThan(0);

    const cleared = await change({ themeColor: null });
    expect(cleared.themeColor).toBeNull();
    expect(cleared.themeRevision).toBeGreaterThanOrEqual(first.themeRevision);

    await change({
      themeColor: first.themeColor,
      themeRevision: first.themeRevision,
    });
    expect(await read()).toMatchObject({
      themeColor: '#386A20',
      themeRevision: first.themeRevision,
      fontRevision: 0,
    });
    await owner.http
      .patch('/api/preferences')
      .send({ themeColor: 'red;}' })
      .expect(400);
  });

  it('makes one font of its files, for the owner only', async () => {
    const font = await upload(
      fakeFont('Lexend', 700),
      fakeFont('Lexend'),
      fakeFont('Lexend', 400, true),
    );
    expect(font.name).toBe('Lexend');
    expect(font.files.map((file) => [file.weight, file.isItalic])).toEqual([
      [700, false],
      [400, false],
      [400, true],
    ]);

    const path = `/api/fonts/${font.id}/files/${font.files[0].id}`;
    const file = await owner.http.get(path).expect(200);
    expect(file.headers['content-type']).toBe('font/ttf');
    const stranger = await ctx.registerUser('Stranger');
    await stranger.http.get(path).expect(404);
    await stranger.http.delete(`/api/fonts/${font.id}`).expect(404);
  });

  it('refuses what is not a font', async () => {
    for (const file of [
      Buffer.from('<html>'),
      Buffer.from('wOF2 and more bytes'),
      fakeFont('Cut').subarray(0, 60),
    ]) {
      await owner.http
        .post('/api/fonts')
        .attach('files', file, 'x.ttf')
        .expect(400);
    }
    await owner.http.post('/api/fonts').expect(400);
  });

  it('goes back to the usual font when the default is deleted', async () => {
    const font = await upload(fakeFont('Lexend'));
    await change({ font: font.id });
    await owner.http.delete(`/api/fonts/${font.id}`).expect(204);
    expect((await read()).font).toBeNull();
    const left = await owner.http.get('/api/fonts').expect(200);
    expect(left.body).toEqual([]);
  });
});
