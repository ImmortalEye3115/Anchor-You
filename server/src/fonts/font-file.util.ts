/** What a .ttf or .otf file says about itself. */
export interface FontFacts {
  family: string;
  weight: number;
  isItalic: boolean;
  /** One file for every weight. */
  isVariable: boolean;
  extension: 'ttf' | 'otf';
}

const SIGNATURES: Record<number, FontFacts['extension']> = {
  0x00010000: 'ttf',
  0x74727565: 'ttf', // true
  0x4f54544f: 'otf', // OTTO
};

const FAMILY = 1;
const TYPOGRAPHIC_FAMILY = 16;
const ENGLISH = 0x409;
const WINDOWS = 3;
const MAC = 1;

/** Null for anything that isn't a font the phones and browsers can both use. */
export function readFontFile(file: Buffer): FontFacts | null {
  try {
    const extension = SIGNATURES[file.readUInt32BE(0)];
    if (!extension) return null;

    const tables = new Map<string, Buffer>();
    const tableCount = file.readUInt16BE(4);
    for (let i = 0; i < tableCount; i++) {
      const entry = 12 + i * 16;
      const start = file.readUInt32BE(entry + 8);
      const end = start + file.readUInt32BE(entry + 12);
      if (end > file.length) return null;
      tables.set(
        file.toString('latin1', entry, entry + 4),
        file.subarray(start, end),
      );
    }
    const names = tables.get('name');
    if (!names || !tables.has('cmap') || !tables.has('head')) return null;

    const os2 = tables.get('OS/2');
    const weight = os2?.readUInt16BE(4) ?? 400;
    return {
      family: readFamily(names) ?? 'Font',
      weight: Math.min(900, Math.max(100, Math.round(weight / 100) * 100)),
      isItalic: os2
        ? (os2.readUInt16BE(62) & 1) === 1
        : (tables.get('head')!.readUInt16BE(44) & 2) === 2,
      isVariable: tables.has('fvar'),
      extension,
    };
  } catch (error) {
    // Cut short, or made to look like a font.
    if (error instanceof RangeError) return null;
    throw error;
  }
}

function readFamily(table: Buffer): string | null {
  const strings = table.readUInt16BE(4);
  let best: { name: string; rank: number } | null = null;
  for (let i = 0; i < table.readUInt16BE(2); i++) {
    const at = 6 + i * 12;
    const platform = table.readUInt16BE(at);
    const nameId = table.readUInt16BE(at + 6);
    if (nameId !== FAMILY && nameId !== TYPOGRAPHIC_FAMILY) continue;
    if (platform !== WINDOWS && platform !== MAC) continue;
    const start = strings + table.readUInt16BE(at + 10);
    const raw = table.subarray(start, start + table.readUInt16BE(at + 8));
    const text =
      platform === WINDOWS
        ? Buffer.from(raw.subarray(0, raw.length & ~1))
            .swap16()
            .toString('utf16le')
        : raw.toString('latin1');
    const name = text
      // eslint-disable-next-line no-control-regex
      .replace(/[\u0000-\u001f\u007f]/g, '')
      .trim()
      .slice(0, 80);
    if (!name) continue;
    const rank =
      (nameId === TYPOGRAPHIC_FAMILY ? 4 : 0) +
      (platform === WINDOWS ? 1 : 0) +
      (table.readUInt16BE(at + 4) === ENGLISH ? 2 : 0);
    if (!best || rank > best.rank) best = { name, rank };
  }
  return best?.name ?? null;
}
