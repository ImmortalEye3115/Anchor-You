interface StoredOp {
  insert?: unknown;
  attributes?: Record<string, unknown>;
}

/** The note with every checklist item unticked; null when none is ticked. */
export function uncheckItems(content: string | null): string | null {
  if (!content?.includes('"checked"')) return null;
  let stored: { ops?: StoredOp[] };
  try {
    stored = JSON.parse(content) as { ops?: StoredOp[] };
  } catch {
    return null;
  }
  if (!Array.isArray(stored?.ops)) return null;
  let isChanged = false;
  const ops = stored.ops.map((op) => {
    if (op.attributes?.list !== 'checked') return op;
    isChanged = true;
    return { ...op, attributes: { ...op.attributes, list: 'unchecked' } };
  });
  return isChanged ? JSON.stringify({ ...stored, ops }) : null;
}
