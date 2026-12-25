import { createHash } from 'node:crypto';

import Redis from 'ioredis';

/** Default TTLs (in seconds) aligned with docs/10-AI_SPEC.md and TrustTag reads. */
export const CACHE_TTL = {
  policyAnswerSeconds: 24 * 60 * 60, // 24 hours
  policyTermsSeconds: 60 * 60, // 1 hour
  productSeconds: 10 * 60, // 10 minutes
  authorisedProductsSeconds: 5 * 60, // 5 minutes
  publicQrSeconds: 2 * 60, // 2 minutes
  rateLimitSeconds: 60, // 1 minute
} as const;

export interface CacheClient {
  get<T>(key: string): Promise<T | null>;
  set<T>(key: string, value: T, ttlSeconds: number): Promise<void>;
  del(key: string): Promise<void>;
  delByPrefix(prefix: string): Promise<number>;
  ping(): Promise<boolean>;
  close(): Promise<void>;
}

/** Normalise free text before hashing so cache hits ignore casing & extra spaces. */
export function normaliseCacheText(input: string): string {
  return input.trim().toLowerCase().replace(/\s+/g, ' ');
}

function sha256Short(input: string): string {
  return createHash('sha256').update(input, 'utf8').digest('hex').slice(0, 32);
}

/**
 * Deterministic key builders. Never put raw phone numbers, customer names,
 * invoice contents, or full prompts directly inside Redis keys.
 */
export const cacheKeys = {
  policyAnswer(policyId: string, policyVersion: number, question: string): string {
    const hash = sha256Short(normaliseCacheText(question));
    return `tt:ai:qa:${policyId}:v${policyVersion}:${hash}`;
  },
  policyTerms(policyId: string, policyVersion: number): string {
    return `tt:policy:${policyId}:v${policyVersion}`;
  },
  product(productId: string): string {
    return `tt:product:${productId}`;
  },
  authorisedProducts(retailerId: string): string {
    return `tt:auth:products:${retailerId}`;
  },
  publicQrVerification(warrantyId: string, qrToken: string): string {
    return `tt:qr:${warrantyId}:${sha256Short(qrToken)}`;
  },
  rateLimit(uid: string, bucket: string): string {
    return `tt:rl:${bucket}:${uid}`;
  },
} as const;

interface MemoryEntry {
  json: string;
  expiresAtMs: number;
}

/**
 * In-memory TTL cache implementing CacheClient.
 * Used in unit tests and as a safe local fallback when REDIS_URL is unset.
 */
export class MemoryCacheClient implements CacheClient {
  private readonly store = new Map<string, MemoryEntry>();
  private readonly now: () => number;

  constructor(now: () => number = () => Date.now()) {
    this.now = now;
  }

  async get<T>(key: string): Promise<T | null> {
    const entry = this.store.get(key);
    if (!entry) return null;
    if (this.now() >= entry.expiresAtMs) {
      this.store.delete(key);
      return null;
    }
    return JSON.parse(entry.json) as T;
  }

  async set<T>(key: string, value: T, ttlSeconds: number): Promise<void> {
    if (ttlSeconds <= 0 || value === undefined) return;
    this.store.set(key, {
      json: JSON.stringify(value),
      expiresAtMs: this.now() + ttlSeconds * 1000,
    });
  }

  async del(key: string): Promise<void> {
    this.store.delete(key);
  }

  async delByPrefix(prefix: string): Promise<number> {
    let removed = 0;
    for (const key of Array.from(this.store.keys())) {
      if (key.startsWith(prefix)) {
        this.store.delete(key);
        removed += 1;
      }
    }
    return removed;
  }

  async ping(): Promise<boolean> {
    return true;
  }

  async close(): Promise<void> {
    this.store.clear();
  }
}

/** Minimal interface matching the ioredis methods we use (easy to mock in tests). */
export interface RedisLike {
  get(key: string): Promise<string | null>;
  set(key: string, value: string, expiryMode: 'EX', ttlSeconds: number): Promise<unknown>;
  del(...keys: string[]): Promise<number>;
  scan(
    cursor: string,
    matchOption: 'MATCH',
    pattern: string,
    countOption: 'COUNT',
    count: number,
  ): Promise<[string, string[]]>;
  ping(): Promise<string>;
  quit(): Promise<unknown>;
}

/**
 * Fail-open Redis cache client for Cloud Functions.
 * If Redis is unreachable or throws, reads return null and writes no-op so
 * core warranty workflows never crash because of cache availability.
 */
export class RedisCacheClient implements CacheClient {
  private readonly redis: RedisLike;

  constructor(redis: RedisLike) {
    this.redis = redis;
  }

  async get<T>(key: string): Promise<T | null> {
    try {
      const raw = await this.redis.get(key);
      if (!raw) return null;
      return JSON.parse(raw) as T;
    } catch {
      return null;
    }
  }

  async set<T>(key: string, value: T, ttlSeconds: number): Promise<void> {
    if (ttlSeconds <= 0 || value === undefined) return;
    try {
      await this.redis.set(key, JSON.stringify(value), 'EX', Math.ceil(ttlSeconds));
    } catch {
      // Fail open: cache write failure must not break business writes.
    }
  }

  async del(key: string): Promise<void> {
    try {
      await this.redis.del(key);
    } catch {
      // Fail open.
    }
  }

  async delByPrefix(prefix: string): Promise<number> {
    let cursor = '0';
    let removed = 0;
    try {
      do {
        const [nextCursor, keys] = await this.redis.scan(
          cursor,
          'MATCH',
          `${prefix}*`,
          'COUNT',
          100,
        );
        cursor = nextCursor;
        if (keys.length > 0) {
          removed += await this.redis.del(...keys);
        }
      } while (cursor !== '0');
      return removed;
    } catch {
      return removed;
    }
  }

  async ping(): Promise<boolean> {
    try {
      return (await this.redis.ping()) === 'PONG';
    } catch {
      return false;
    }
  }

  async close(): Promise<void> {
    try {
      await this.redis.quit();
    } catch {
      // Ignore shutdown error.
    }
  }
}

/** Cache-aside helper: returns cached value on hit, otherwise loads & stores it. */
export async function getOrSet<T>(
  cache: CacheClient,
  key: string,
  ttlSeconds: number,
  loader: () => Promise<T>,
): Promise<{ value: T; hit: boolean }> {
  const cached = await cache.get<T>(key);
  if (cached !== null) {
    return { value: cached, hit: true };
  }
  const fresh = await loader();
  if (fresh !== null && fresh !== undefined) {
    await cache.set(key, fresh, ttlSeconds);
  }
  return { value: fresh, hit: false };
}

/**
 * Factory choosing Redis when REDIS_URL is configured (use rediss:// TLS in prod,
 * e.g. Upstash Redis free tier or local Docker redis://127.0.0.1:6379),
 * falling back to MemoryCacheClient otherwise.
 */
export function createCacheFromEnv(env: NodeJS.ProcessEnv = process.env): CacheClient {
  const redisUrl = env.REDIS_URL?.trim();
  if (!redisUrl) {
    return new MemoryCacheClient();
  }
  const client = new Redis(redisUrl, {
    lazyConnect: true,
    connectTimeout: 2000,
    maxRetriesPerRequest: 1,
    enableOfflineQueue: false,
  });
  return new RedisCacheClient(client);
}
