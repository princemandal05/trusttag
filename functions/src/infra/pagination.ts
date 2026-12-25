import { z } from 'zod';

export const DEFAULT_PAGE_SIZE = 20;
export const MAX_PAGE_SIZE = 100;

/** Zod schema validated at the start of every paginated Cloud Function. */
export const paginationRequestSchema = z.object({
  limit: z.number().int().min(1).max(MAX_PAGE_SIZE).default(DEFAULT_PAGE_SIZE),
  cursor: z.string().min(1).max(512).optional(),
});

export type PaginationRequest = z.infer<typeof paginationRequestSchema>;

export interface PaginatedResult<T> {
  items: T[];
  nextCursor: string | null;
  hasMore: boolean;
  limit: number;
}

/** Encode an opaque cursor (safe for URLs and JSON API responses). */
export function encodeCursor(value: string | number): string {
  return Buffer.from(JSON.stringify({ k: value }), 'utf8').toString('base64url');
}

/** Decode an opaque cursor. Returns null if malformed or tampered. */
export function decodeCursor(cursor: string | undefined): string | number | null {
  if (!cursor) return null;
  try {
    const parsed = JSON.parse(Buffer.from(cursor, 'base64url').toString('utf8')) as unknown;
    if (
      typeof parsed === 'object' &&
      parsed !== null &&
      'k' in parsed &&
      (typeof (parsed as { k: unknown }).k === 'string' ||
        typeof (parsed as { k: unknown }).k === 'number')
    ) {
      return (parsed as { k: string | number }).k;
    }
    return null;
  } catch {
    return null;
  }
}

/**
 * Pure cursor-based pagination helper over an already-ordered array.
 * Mirrors Firestore's `limit(limit + 1)` + `startAfter(cursor)` pattern.
 */
export function paginateSlice<T>(
  orderedItems: readonly T[],
  request: Partial<PaginationRequest>,
  getCursorKey: (item: T) => string | number,
): PaginatedResult<T> {
  const { limit, cursor } = paginationRequestSchema.parse(request);
  const cursorKey = decodeCursor(cursor);

  let startIndex = 0;
  if (cursorKey !== null) {
    const matchIndex = orderedItems.findIndex((item) => getCursorKey(item) === cursorKey);
    startIndex = matchIndex >= 0 ? matchIndex + 1 : 0;
  }

  const window = orderedItems.slice(startIndex, startIndex + limit + 1);
  const hasMore = window.length > limit;
  const items = hasMore ? window.slice(0, limit) : window;
  const lastItem = items[items.length - 1];
  const nextCursor =
    hasMore && lastItem !== undefined ? encodeCursor(getCursorKey(lastItem)) : null;

  return {
    items,
    nextCursor,
    hasMore,
    limit,
  };
}
