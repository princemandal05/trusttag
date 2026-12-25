/**
 * Firestore-safe batch loading utilities to prevent N+1 query patterns.
 * Use these instead of calling `getDoc` / `where` inside a `for` loop.
 */

export const FIRESTORE_IN_QUERY_LIMIT = 30;
export const FIRESTORE_GET_ALL_LIMIT = 100;

/** Deduplicate IDs (preserving first-seen order) and split into bounded chunks. */
export function chunkUniqueIds(
  ids: readonly string[],
  chunkSize: number = FIRESTORE_IN_QUERY_LIMIT,
): string[][] {
  if (chunkSize <= 0) {
    throw new Error('chunkSize must be positive');
  }
  const unique = Array.from(new Set(ids.filter((id) => id.length > 0)));
  const chunks: string[][] = [];
  for (let i = 0; i < unique.length; i += chunkSize) {
    chunks.push(unique.slice(i, i + chunkSize));
  }
  return chunks;
}

/**
 * Fetch many documents by ID in bounded parallel batches and return a Map
 * for O(1) lookup (eliminates N+1 queries).
 */
export async function batchGetByIds<T>(
  ids: readonly string[],
  fetchChunk: (chunk: string[]) => Promise<readonly T[]>,
  getId: (item: T) => string,
  chunkSize: number = FIRESTORE_GET_ALL_LIMIT,
): Promise<Map<string, T>> {
  const chunks = chunkUniqueIds(ids, chunkSize);
  const result = new Map<string, T>();
  if (chunks.length === 0) return result;

  const pages = await Promise.all(chunks.map((chunk) => fetchChunk(chunk)));
  for (const page of pages) {
    for (const item of page) {
      result.set(getId(item), item);
    }
  }
  return result;
}

/**
 * Join related records onto a list of rows using a single batched lookup
 * instead of issuing one query per row.
 */
export async function enrichWithBatchLookup<TRow, TEntity, TOut>(
  rows: readonly TRow[],
  getForeignKey: (row: TRow) => string | undefined | null,
  loadByIds: (uniqueIds: string[]) => Promise<Map<string, TEntity>>,
  combine: (row: TRow, entity: TEntity | null) => TOut,
): Promise<TOut[]> {
  const foreignKeys = rows
    .map(getForeignKey)
    .filter((id): id is string => typeof id === 'string' && id.length > 0);
  const uniqueIds = Array.from(new Set(foreignKeys));
  if (uniqueIds.length === 0) {
    return rows.map((row) => combine(row, null));
  }
  const byId = await loadByIds(uniqueIds);
  return rows.map((row) => {
    const fk = getForeignKey(row);
    const entity = fk ? (byId.get(fk) ?? null) : null;
    return combine(row, entity);
  });
}
