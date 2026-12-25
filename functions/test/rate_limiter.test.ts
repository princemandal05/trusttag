import { describe, expect, it, vi } from 'vitest';

import {
  MemoryRateLimitStore,
  RATE_LIMIT_POLICIES,
  RateLimitExceededError,
  RedisRateLimitStore,
  applyRateLimitHeaders,
  buildRateLimitKey,
  checkRateLimit,
  enforceRateLimit,
  hashRateLimitSubject,
  type RedisRateLimitLike,
} from '../src/infra/rate_limiter.js';

describe('rate_limiter (MemoryRateLimitStore)', () => {
  it('allows requests up to maxRequests then blocks with retryAfterSeconds', async () => {
    const store = new MemoryRateLimitStore();
    const policy = { bucket: 'ai_assistant', maxRequests: 3, windowSeconds: 60 };
    const t0 = 1_700_000_000_000;

    const r1 = await checkRateLimit(store, policy, 'user-1', t0);
    const r2 = await checkRateLimit(store, policy, 'user-1', t0 + 5_000);
    const r3 = await checkRateLimit(store, policy, 'user-1', t0 + 10_000);
    const r4 = await checkRateLimit(store, policy, 'user-1', t0 + 15_000);

    expect(r1).toMatchObject({ allowed: true, remaining: 2, retryAfterSeconds: 0 });
    expect(r2).toMatchObject({ allowed: true, remaining: 1 });
    expect(r3).toMatchObject({ allowed: true, remaining: 0 });
    expect(r4.allowed).toBe(false);
    expect(r4.remaining).toBe(0);
    expect(r4.retryAfterSeconds).toBe(45);

    // Different user has independent quota.
    const other = await checkRateLimit(store, policy, 'user-2', t0 + 15_000);
    expect(other.allowed).toBe(true);
    expect(other.remaining).toBe(2);

    // Next window resets counter cleanly.
    const nextWindow = await checkRateLimit(store, policy, 'user-1', t0 + 60_000);
    expect(nextWindow.allowed).toBe(true);
    expect(nextWindow.remaining).toBe(2);
  });

  it('throws RateLimitExceededError with resource-exhausted code in enforceRateLimit', async () => {
    const store = new MemoryRateLimitStore();
    const policy = { bucket: 'auth_attempt', maxRequests: 1, windowSeconds: 30 };
    const t0 = 1_700_000_000_000;

    await enforceRateLimit(store, policy, '203.0.113.10', t0);
    await expect(enforceRateLimit(store, policy, '203.0.113.10', t0 + 1_000)).rejects.toSatisfy(
      (err: unknown) =>
        err instanceof RateLimitExceededError &&
        err.code === 'resource-exhausted' &&
        err.retryAfterSeconds === 29,
    );
  });

  it('hashes raw subjects so IPs and phones never appear in cache keys', () => {
    const key = buildRateLimitKey('public_qr', '203.0.113.42', 123);
    expect(key).not.toContain('203.0.113.42');
    expect(key).toBe(`tt:rl:public_qr:${hashRateLimitSubject('203.0.113.42')}:123`);
    expect(hashRateLimitSubject(' User@Example.com ')).toBe(
      hashRateLimitSubject('user@example.com'),
    );
  });

  it('rejects invalid policies or empty subjects', async () => {
    const store = new MemoryRateLimitStore();
    await expect(
      checkRateLimit(store, { bucket: 'bad', maxRequests: 0, windowSeconds: 60 }, 'u1'),
    ).rejects.toThrow(/positive/i);
    await expect(checkRateLimit(store, RATE_LIMIT_POLICIES.publicQr, '   ')).rejects.toThrow(
      /non-empty/i,
    );
  });

  it('applies standard rate-limit HTTP headers including Retry-After when blocked', () => {
    const headers = new Map<string, string>();
    const res = {
      setHeader: (name: string, value: string) => {
        headers.set(name, value);
      },
    };

    applyRateLimitHeaders(res, {
      allowed: false,
      limit: 10,
      remaining: 0,
      resetAtMs: 1_700_000_060_000,
      retryAfterSeconds: 42,
    });

    expect(headers.get('X-RateLimit-Limit')).toBe('10');
    expect(headers.get('X-RateLimit-Remaining')).toBe('0');
    expect(headers.get('X-RateLimit-Reset')).toBe('1700000060');
    expect(headers.get('Retry-After')).toBe('42');
  });
});

describe('RedisRateLimitStore', () => {
  it('increments atomically, sets pexpire only on first hit, and fails open on error', async () => {
    const incr = vi
      .fn<RedisRateLimitLike['incr']>()
      .mockResolvedValueOnce(1)
      .mockResolvedValueOnce(2)
      .mockRejectedValueOnce(new Error('Redis down'));
    const pexpire = vi.fn<RedisRateLimitLike['pexpire']>().mockResolvedValue(1);

    const store = new RedisRateLimitStore({ incr, pexpire });
    const now = 1_700_000_000_000;

    const first = await store.increment('k1', 60_000, now);
    const second = await store.increment('k1', 60_000, now);
    const fallback = await store.increment('k1', 60_000, now);

    expect(first.count).toBe(1);
    expect(second.count).toBe(2);
    expect(fallback.count).toBe(1);
    expect(pexpire).toHaveBeenCalledTimes(1);
    expect(pexpire).toHaveBeenCalledWith('k1', 60_000);
  });
});
