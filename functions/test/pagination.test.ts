import { describe, expect, it } from 'vitest';

import {
  DEFAULT_PAGE_SIZE,
  MAX_PAGE_SIZE,
  decodeCursor,
  encodeCursor,
  paginateSlice,
  paginationRequestSchema,
} from '../src/infra/pagination.js';

describe('paginationRequestSchema', () => {
  it('applies default limit and accepts valid cursor', () => {
    const parsed = paginationRequestSchema.parse({ cursor: encodeCursor('wt-2') });
    expect(parsed.limit).toBe(DEFAULT_PAGE_SIZE);
    expect(decodeCursor(parsed.cursor)).toBe('wt-2');
  });

  it('rejects limits below 1 or above MAX_PAGE_SIZE', () => {
    expect(() => paginationRequestSchema.parse({ limit: 0 })).toThrow();
    expect(() => paginationRequestSchema.parse({ limit: MAX_PAGE_SIZE + 1 })).toThrow();
  });
});

describe('cursor codec', () => {
  it('round-trips string and numeric cursor keys safely', () => {
    expect(decodeCursor(encodeCursor('wt-2026-0001'))).toBe('wt-2026-0001');
    expect(decodeCursor(encodeCursor(42))).toBe(42);
  });

  it('returns null for missing or tampered cursor strings', () => {
    expect(decodeCursor(undefined)).toBeNull();
    expect(decodeCursor('not-valid-base64!!!')).toBeNull();
    expect(decodeCursor(Buffer.from('{"wrong":1}').toString('base64url'))).toBeNull();
  });
});

describe('paginateSlice', () => {
  const rows = [
    { id: 'w1' },
    { id: 'w2' },
    { id: 'w3' },
    { id: 'w4' },
    { id: 'w5' },
  ];

  it('traverses all pages with zero duplicates and ends with null nextCursor', () => {
    const seen: string[] = [];
    let cursor: string | undefined;
    let pages = 0;

    do {
      const page = paginateSlice(rows, { limit: 2, cursor }, (r) => r.id);
      seen.push(...page.items.map((r) => r.id));
      cursor = page.nextCursor ?? undefined;
      pages += 1;
      expect(page.hasMore).toBe(page.nextCursor !== null);
    } while (cursor !== undefined);

    expect(pages).toBe(3);
    expect(seen).toEqual(['w1', 'w2', 'w3', 'w4', 'w5']);
  });

  it('handles exact page-size boundary cleanly without extra empty page', () => {
    const page = paginateSlice(rows.slice(0, 2), { limit: 2 }, (r) => r.id);
    expect(page.items).toHaveLength(2);
    expect(page.hasMore).toBe(false);
    expect(page.nextCursor).toBeNull();
  });

  it('handles empty input and unknown cursors safely', () => {
    const empty = paginateSlice([], { limit: 10 }, (r: { id: string }) => r.id);
    expect(empty.items).toEqual([]);
    expect(empty.hasMore).toBe(false);
    expect(empty.nextCursor).toBeNull();

    const reset = paginateSlice(rows, { limit: 2, cursor: encodeCursor('missing') }, (r) => r.id);
    expect(reset.items.map((r) => r.id)).toEqual(['w1', 'w2']);
  });
});
