import { describe, expect, it, vi } from 'vitest';

import type { HttpResLike } from '../src/infra/compression.js';
import {
  buildHealthPayload,
  executeWithFailover,
  selectBalancedTarget,
  sendHealthResponse,
  type BalancedTarget,
} from '../src/infra/load_balancer.js';

const targets: BalancedTarget[] = [
  { id: 'mum', region: 'asia-south1', baseUrl: 'https://mum.example', healthy: true, weight: 2, latencyMs: 40 },
  { id: 'del', region: 'asia-south2', baseUrl: 'https://del.example', healthy: true, weight: 1, latencyMs: 18 },
  { id: 'old', region: 'us-central1', baseUrl: 'https://us.example', healthy: false, weight: 5, latencyMs: 5 },
];

describe('health checks', () => {
  it('returns ok / degraded / down properly and responds with 200 or 503', () => {
    const ok = buildHealthPayload({
      service: 'trusttag-api',
      region: 'asia-south1',
      checks: { firestore: { ok: true, latencyMs: 12 }, redis: { ok: true, latencyMs: 3 } },
      nowIso: '2026-12-25T00:00:00.000Z',
    });
    expect(ok.status).toBe('ok');

    const degraded = buildHealthPayload({
      service: 'trusttag-api',
      region: 'asia-south1',
      checks: { firestore: { ok: true }, redis: { ok: false } },
      criticalChecks: ['firestore'],
    });
    expect(degraded.status).toBe('degraded');

    const down = buildHealthPayload({
      service: 'trusttag-api',
      region: 'asia-south1',
      checks: { firestore: { ok: false } },
      criticalChecks: ['firestore'],
    });
    expect(down.status).toBe('down');

    const headers = new Map<string, string>();
    let statusCode = 0;
    const res: HttpResLike = {
      status(code: number) {
        statusCode = code;
        return res;
      },
      setHeader(name: string, value: string) {
        headers.set(name.toLowerCase(), value);
      },
      send() {
        // noop
      },
    };

    expect(sendHealthResponse(res, degraded)).toBe(200);
    expect(statusCode).toBe(200);
    expect(headers.get('cache-control')).toBe('no-store');

    expect(sendHealthResponse(res, down)).toBe(503);
    expect(statusCode).toBe(503);
  });
});

describe('selectBalancedTarget', () => {
  it('skips unhealthy targets and honors round_robin, weighted, and least_latency', () => {
    expect(selectBalancedTarget(targets, 'round_robin', 0)?.id).toBe('mum');
    expect(selectBalancedTarget(targets, 'round_robin', 1)?.id).toBe('del');
    expect(selectBalancedTarget(targets, 'round_robin', 2)?.id).toBe('mum');

    // Weighted order: mum, mum, del
    expect(selectBalancedTarget(targets, 'weighted', 0)?.id).toBe('mum');
    expect(selectBalancedTarget(targets, 'weighted', 1)?.id).toBe('mum');
    expect(selectBalancedTarget(targets, 'weighted', 2)?.id).toBe('del');

    // Unhealthy lowest-latency target ('old', 5ms) is skipped in favor of 'del' (18ms)
    expect(selectBalancedTarget(targets, 'least_latency')?.id).toBe('del');

    expect(
      selectBalancedTarget(
        targets.map((t) => ({ ...t, healthy: false })),
        'round_robin',
      ),
    ).toBeNull();
  });
});

describe('executeWithFailover', () => {
  it('fails over from failed primary target to healthy backup', async () => {
    const op = vi
      .fn<(t: BalancedTarget) => Promise<string>>()
      .mockRejectedValueOnce(new Error('503 upstream timeout'))
      .mockResolvedValueOnce('ok-from-backup');

    const outcome = await executeWithFailover(targets, op, { strategy: 'least_latency' });
    expect(outcome).toEqual({
      result: 'ok-from-backup',
      target: targets[0],
      attempts: 2,
    });
    expect(op).toHaveBeenCalledTimes(2);
    expect(op.mock.calls[0]?.[0].id).toBe('del');
    expect(op.mock.calls[1]?.[0].id).toBe('mum');
  });

  it('throws when no healthy targets exist or all attempts fail', async () => {
    await expect(
      executeWithFailover(
        targets.map((t) => ({ ...t, healthy: false })),
        async () => 'never',
      ),
    ).rejects.toThrow(/No healthy/i);

    await expect(
      executeWithFailover(
        targets,
        async () => {
          throw new Error('backend down');
        },
        { maxAttempts: 1 },
      ),
    ).rejects.toThrow(/backend down/);
  });
});
