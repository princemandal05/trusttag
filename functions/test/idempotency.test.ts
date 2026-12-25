import { describe, expect, it, vi } from 'vitest';

import {
  DEFAULT_IDEMPOTENCY_TTL_SECONDS,
  IdempotencyConflictError,
  MemoryIdempotencyStore,
  buildIdempotencyStorageKey,
  computePayloadFingerprint,
  executeIdempotent,
  idempotencyKeySchema,
} from '../src/infra/idempotency.js';

describe('idempotency', () => {
  it('replays cached result on duplicate key with matching payload regardless of key order', async () => {
    const store = new MemoryIdempotencyStore();
    const op = vi.fn().mockResolvedValue({ renewalId: 'ren-101', amountInr: 1499 });
    const t0 = 1_700_000_000_000;

    const first = await executeIdempotent(
      store,
      {
        scope: 'renew_warranty',
        key: 'req-uuid-12345678',
        payload: { warrantyId: 'wt-1', planId: 'plan-a' },
        nowMs: t0,
      },
      op,
    );
    const replay = await executeIdempotent(
      store,
      {
        scope: 'renew_warranty',
        key: 'req-uuid-12345678',
        payload: { planId: 'plan-a', warrantyId: 'wt-1' },
        nowMs: t0 + 5_000,
      },
      op,
    );

    expect(first).toEqual({
      value: { renewalId: 'ren-101', amountInr: 1499 },
      replayed: false,
    });
    expect(replay).toEqual({
      value: { renewalId: 'ren-101', amountInr: 1499 },
      replayed: true,
    });
    expect(op).toHaveBeenCalledTimes(1);
  });

  it('rejects reusing the same key with a different payload', async () => {
    const store = new MemoryIdempotencyStore();
    await executeIdempotent(
      store,
      {
        scope: 'issue_warranty',
        key: 'issue-key-00001',
        payload: { serial: 'AS-123456' },
      },
      async () => ({ warrantyId: 'wt-1' }),
    );

    await expect(
      executeIdempotent(
        store,
        {
          scope: 'issue_warranty',
          key: 'issue-key-00001',
          payload: { serial: 'AS-999999' },
        },
        async () => ({ warrantyId: 'wt-2' }),
      ),
    ).rejects.toSatisfy(
      (err: unknown) => err instanceof IdempotencyConflictError && err.code === 'already-exists',
    );
  });

  it('rejects concurrent in-progress duplicate requests and releases lock on failure', async () => {
    const store = new MemoryIdempotencyStore();
    const scoped = buildIdempotencyStorageKey('submit_claim', 'claim-key-1234');
    const fp = computePayloadFingerprint({ warrantyId: 'wt-1' });
    await store.reserve(scoped, fp, DEFAULT_IDEMPOTENCY_TTL_SECONDS, 1_000);

    await expect(
      executeIdempotent(
        store,
        {
          scope: 'submit_claim',
          key: 'claim-key-1234',
          payload: { warrantyId: 'wt-1' },
          nowMs: 1_500,
        },
        async () => ({ claimId: 'clm-1' }),
      ),
    ).rejects.toSatisfy(
      (err: unknown) => err instanceof IdempotencyConflictError && err.code === 'aborted',
    );

    // Failed attempt releases reservation so client can safely retry
    let attempts = 0;
    await expect(
      executeIdempotent(
        store,
        {
          scope: 'submit_claim',
          key: 'claim-key-retry',
          payload: { warrantyId: 'wt-2' },
        },
        async () => {
          attempts += 1;
          throw new Error('transient failure');
        },
      ),
    ).rejects.toThrow('transient failure');

    const retried = await executeIdempotent(
      store,
      {
        scope: 'submit_claim',
        key: 'claim-key-retry',
        payload: { warrantyId: 'wt-2' },
      },
      async () => {
        attempts += 1;
        return { claimId: 'clm-2' };
      },
    );
    expect(retried).toEqual({ value: { claimId: 'clm-2' }, replayed: false });
    expect(attempts).toBe(2);
  });

  it('validates idempotency key format and expires old records after TTL', async () => {
    expect(idempotencyKeySchema.safeParse('short').success).toBe(false);
    expect(idempotencyKeySchema.safeParse('has space key').success).toBe(false);
    expect(idempotencyKeySchema.safeParse('valid_key-1234:v1').success).toBe(true);

    const store = new MemoryIdempotencyStore();
    const op = vi.fn().mockResolvedValueOnce({ n: 1 }).mockResolvedValueOnce({ n: 2 });
    const t0 = 1_700_000_000_000;

    await executeIdempotent(
      store,
      { scope: 'renew', key: 'expiring-key-1', payload: { a: 1 }, ttlSeconds: 60, nowMs: t0 },
      op,
    );
    const afterExpiry = await executeIdempotent(
      store,
      {
        scope: 'renew',
        key: 'expiring-key-1',
        payload: { a: 1 },
        ttlSeconds: 60,
        nowMs: t0 + 61_000,
      },
      op,
    );

    expect(afterExpiry).toEqual({ value: { n: 2 }, replayed: false });
    expect(op).toHaveBeenCalledTimes(2);
  });
});
