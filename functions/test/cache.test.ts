import { describe, expect, it, vi } from 'vitest';

import {
  CACHE_TTL,
  MemoryCacheClient,
  RedisCacheClient,
  cacheKeys,
  createCacheFromEnv,
  getOrSet,
  type RedisLike,
} from '../src/infra/cache.js';

describe('cacheKeys', () => {
  it('normalises whitespace and casing and hashes customer question text', () => {
    const k1 = cacheKeys.policyAnswer('polWM', 1, '  Is Water   Damage covered? ');
    const k2 = cacheKeys.policyAnswer('polWM', 1, 'is water damage covered?');

    expect(k1).toBe(k2);
    expect(k1.startsWith('tt:ai:qa:polWM:v1:')).toBe(true);
    expect(k1.toLowerCase()).not.toContain('water');
  });

  it('hashes qr token in public verification cache key', () => {
    const key = cacheKeys.publicQrVerification('wt-01', 'SECRET-QR-TOKEN-99');
    expect(key.startsWith('tt:qr:wt-01:')).toBe(true);
    expect(key).not.toContain('SECRET-QR-TOKEN-99');
  });
});

describe('MemoryCacheClient', () => {
  it('returns hit before TTL expires and null at or after expiry', async () => {
    let nowMs = 1_700_000_000_000;
    const cache = new MemoryCacheClient(() => nowMs);

    await cache.set('tt:product:p1', { name: 'Aster AW-7' }, 60);
    expect(await cache.get<{ name: string }>('tt:product:p1')).toEqual({
      name: 'Aster AW-7',
    });

    nowMs += 59_000;
    expect(await cache.get('tt:product:p1')).not.toBeNull();

    nowMs += 1_000;
    expect(await cache.get('tt:product:p1')).toBeNull();
  });

  it('deletes single keys and keys matching prefix', async () => {
    const cache = new MemoryCacheClient(() => 1_000);
    await cache.set('tt:policy:p1:v1', { a: 1 }, 60);
    await cache.set('tt:policy:p1:v2', { a: 2 }, 60);
    await cache.set('tt:product:p1', { a: 3 }, 60);

    const removed = await cache.delByPrefix('tt:policy:p1:');
    expect(removed).toBe(2);
    expect(await cache.get('tt:policy:p1:v1')).toBeNull();
    expect(await cache.get('tt:product:p1')).toEqual({ a: 3 });

    await cache.del('tt:product:p1');
    expect(await cache.get('tt:product:p1')).toBeNull();
  });
});

describe('getOrSet', () => {
  it('calls loader once on miss and serves cache on hit', async () => {
    const cache = new MemoryCacheClient(() => 1_000);
    const loader = vi.fn(async () => ({ answer: 'Excluded under clause 2.1' }));

    const first = await getOrSet(
      cache,
      cacheKeys.policyAnswer('polWM', 1, 'water damage'),
      CACHE_TTL.policyAnswerSeconds,
      loader,
    );
    const second = await getOrSet(
      cache,
      cacheKeys.policyAnswer('polWM', 1, '  WATER  damage '),
      CACHE_TTL.policyAnswerSeconds,
      loader,
    );

    expect(first.hit).toBe(false);
    expect(second.hit).toBe(true);
    expect(second.value).toEqual(first.value);
    expect(loader).toHaveBeenCalledTimes(1);
  });
});

describe('RedisCacheClient', () => {
  it('reads, writes with EX TTL, scans by prefix, and fails open on errors', async () => {
    const backing = new Map<string, string>();
    const fakeRedis: RedisLike = {
      get: vi.fn(async (k: string) => backing.get(k) ?? null),
      set: vi.fn(async (k: string, v: string) => {
        backing.set(k, v);
        return 'OK';
      }),
      del: vi.fn(async (...keys: string[]) => {
        let count = 0;
        for (const k of keys) {
          if (backing.delete(k)) count += 1;
        }
        return count;
      }),
      scan: vi.fn<RedisLike['scan']>(async (_cursor, _m, pattern) => {
        const prefix = pattern.replace(/\*$/, '');
        const keys = Array.from(backing.keys()).filter((k) => k.startsWith(prefix));
        return ['0', keys];
      }),
      ping: vi.fn(async () => 'PONG'),
      quit: vi.fn(async () => 'OK'),
    };

    const cache = new RedisCacheClient(fakeRedis);
    await cache.set('tt:product:p1', { ok: true }, 120);
    expect(fakeRedis.set).toHaveBeenCalledWith(
      'tt:product:p1',
      JSON.stringify({ ok: true }),
      'EX',
      120,
    );
    expect(await cache.get<{ ok: boolean }>('tt:product:p1')).toEqual({ ok: true });
    expect(await cache.ping()).toBe(true);
    expect(await cache.delByPrefix('tt:product:')).toBe(1);

    // Fail-open behaviour when Redis throws.
    vi.mocked(fakeRedis.get).mockRejectedValueOnce(new Error('ECONNREFUSED'));
    vi.mocked(fakeRedis.set).mockRejectedValueOnce(new Error('ECONNREFUSED'));
    vi.mocked(fakeRedis.ping).mockRejectedValueOnce(new Error('ECONNREFUSED'));
    expect(await cache.get('tt:product:p1')).toBeNull();
    await expect(cache.set('tt:product:p1', { ok: true }, 60)).resolves.toBeUndefined();
    expect(await cache.ping()).toBe(false);
  });
});

describe('createCacheFromEnv', () => {
  it('falls back to MemoryCacheClient when REDIS_URL is unset', async () => {
    const cache = createCacheFromEnv({});
    expect(cache).toBeInstanceOf(MemoryCacheClient);
    expect(await cache.ping()).toBe(true);
  });
});
