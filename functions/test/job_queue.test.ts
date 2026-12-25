import { describe, expect, it, vi } from 'vitest';

import {
  BASE_BACKOFF_MS,
  MAX_BACKOFF_MS,
  MemoryJobQueueStore,
  computeBackoffMs,
  drainDueJobs,
  enqueueJob,
  processNextJob,
} from '../src/infra/job_queue.js';

describe('job_queue', () => {
  it('enqueues idempotently, respects delaySeconds, and completes successfully', async () => {
    const store = new MemoryJobQueueStore();
    const t0 = 1_700_000_000_000;

    const first = await enqueueJob(
      store,
      {
        type: 'data_export',
        payload: { uid: 'cust-1' },
        idempotencyKey: 'export-2026-12-25-cust-1',
        delaySeconds: 10,
      },
      t0,
    );
    const duplicate = await enqueueJob(
      store,
      {
        type: 'data_export',
        payload: { uid: 'cust-1' },
        idempotencyKey: 'export-2026-12-25-cust-1',
      },
      t0 + 1_000,
    );

    expect(duplicate.id).toBe(first.id);
    expect(store.size()).toBe(1);

    // Not due yet
    const handler = vi.fn().mockResolvedValue(undefined);
    expect(await processNextJob(store, { data_export: handler }, { nowMs: t0 + 5_000 })).toBeNull();
    expect(handler).not.toHaveBeenCalled();

    // Due at t0 + 10s
    const outcome = await processNextJob(
      store,
      { data_export: handler },
      { workerId: 'w1', nowMs: t0 + 10_000 },
    );
    expect(outcome).toEqual({
      jobId: first.id,
      type: 'data_export',
      status: 'completed',
      attempts: 1,
    });
    expect(handler).toHaveBeenCalledTimes(1);
  });

  it('retries with exponential backoff, redacts secrets in errors, and dead-letters after maxAttempts', async () => {
    const store = new MemoryJobQueueStore();
    const t0 = 1_700_000_000_000;

    const job = await enqueueJob(
      store,
      {
        type: 'ai_reindex',
        payload: { policyId: 'pol-1' },
        maxAttempts: 2,
      },
      t0,
    );

    const failing = vi
      .fn()
      .mockRejectedValue(new Error('Upstream failed using key AIzaSyDummyExampleKeyForTesting123456'));

    // Attempt 1 fails -> scheduled for retry at t0 + 5s
    const r1 = await processNextJob(store, { ai_reindex: failing }, { nowMs: t0 });
    expect(r1?.status).toBe('failed');
    expect(r1?.attempts).toBe(1);

    const afterFirst = await store.getById(job.id);
    expect(afterFirst?.lastError).not.toContain('AIzaSyDummyExampleKeyForTesting123456');
    expect(afterFirst?.lastError).toContain('[REDACTED]');
    expect(afterFirst?.runAtMs).toBe(t0 + BASE_BACKOFF_MS);

    // Attempt 2 not yet due at t0 + 2s
    expect(await processNextJob(store, { ai_reindex: failing }, { nowMs: t0 + 2_000 })).toBeNull();

    // Attempt 2 fails -> dead_letter
    const r2 = await processNextJob(store, { ai_reindex: failing }, { nowMs: t0 + BASE_BACKOFF_MS });
    expect(r2?.status).toBe('dead_letter');
    expect(r2?.attempts).toBe(2);

    // No longer claimed
    expect(await processNextJob(store, { ai_reindex: failing }, { nowMs: t0 + 600_000 })).toBeNull();
  });

  it('drains due jobs up to maxJobs bound and dead-letters unknown handlers', async () => {
    const store = new MemoryJobQueueStore();
    const t0 = 1_700_000_000_000;

    await enqueueJob(store, { type: 'expiry_reminder', payload: { idx: 1 } }, t0);
    await enqueueJob(store, { type: 'expiry_reminder', payload: { idx: 2 } }, t0 + 1);
    await enqueueJob(store, { type: 'audit_digest', payload: {} }, t0 + 2);

    const outcomes = await drainDueJobs(
      store,
      { expiry_reminder: async () => undefined },
      { maxJobs: 2, nowMs: t0 + 10 },
    );
    expect(outcomes).toHaveLength(2);
    expect(outcomes.every((o) => o.status === 'completed')).toBe(true);

    const third = await processNextJob(store, {}, { nowMs: t0 + 20 });
    expect(third?.status).toBe('dead_letter');
  });

  it('rejects injection keys in job payloads and computes capped backoff', async () => {
    const store = new MemoryJobQueueStore();
    await expect(
      enqueueJob(store, { type: 'data_export', payload: { $ne: null } }),
    ).rejects.toThrow(/operator/i);

    expect(computeBackoffMs(1, 5_000, MAX_BACKOFF_MS)).toBe(5_000);
    expect(computeBackoffMs(2, 5_000, MAX_BACKOFF_MS)).toBe(10_000);
    expect(computeBackoffMs(20, 5_000, MAX_BACKOFF_MS)).toBe(MAX_BACKOFF_MS);
  });
});
