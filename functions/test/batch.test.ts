import { describe, expect, it, vi } from 'vitest';

import {
  FIRESTORE_IN_QUERY_LIMIT,
  batchGetByIds,
  chunkUniqueIds,
  enrichWithBatchLookup,
} from '../src/infra/batch.js';

describe('chunkUniqueIds', () => {
  it('deduplicates, drops empty ids, and splits into bounded chunks', () => {
    const ids = ['a', 'b', 'a', '', 'c', 'd', 'e'];
    expect(chunkUniqueIds(ids, 2)).toEqual([['a', 'b'], ['c', 'd'], ['e']]);
  });

  it('rejects non-positive chunkSize', () => {
    expect(() => chunkUniqueIds(['a'], 0)).toThrow();
  });
});

describe('batchGetByIds', () => {
  it('fetches unique ids once across bounded parallel chunks', async () => {
    const ids = Array.from({ length: 65 }, (_, i) => `p-${i % 35}`);
    const fetcher = vi.fn(async (chunk: string[]) =>
      chunk.map((id) => ({ id, name: `Item ${id}` })),
    );

    const map = await batchGetByIds(
      ids,
      fetcher,
      (item) => item.id,
      FIRESTORE_IN_QUERY_LIMIT,
    );

    // 35 unique IDs with limit 30 -> exactly 2 batched queries instead of 65!
    expect(fetcher).toHaveBeenCalledTimes(2);
    expect(map.size).toBe(35);
    expect(map.get('p-0')).toEqual({ id: 'p-0', name: 'Item p-0' });
  });

  it('does not invoke fetcher for empty id list', async () => {
    const fetcher = vi.fn(async () => []);
    const map = await batchGetByIds([], fetcher, (x: { id: string }) => x.id);
    expect(fetcher).not.toHaveBeenCalled();
    expect(map.size).toBe(0);
  });
});

describe('enrichWithBatchLookup', () => {
  it('joins related policies to 50 warranties in a single batched lookup', async () => {
    const warranties = Array.from({ length: 50 }, (_, i) => ({
      id: `wt-${i}`,
      policyId: `pol-${i % 3}`,
    }));
    const loader = vi.fn(async (uniqueIds: string[]) => {
      return new Map(uniqueIds.map((id) => [id, { id, title: `Policy ${id}` }]));
    });

    const enriched = await enrichWithBatchLookup(
      warranties,
      (w) => w.policyId,
      loader,
      (w, policy) => ({ ...w, policyTitle: policy?.title ?? null }),
    );

    expect(loader).toHaveBeenCalledTimes(1);
    expect(loader.mock.calls[0]?.[0]).toEqual(['pol-0', 'pol-1', 'pol-2']);
    expect(enriched).toHaveLength(50);
    expect(enriched[0]?.policyTitle).toBe('Policy pol-0');
    expect(enriched[49]?.policyTitle).toBe('Policy pol-1');
  });
});
