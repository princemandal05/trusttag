import { createHash } from 'node:crypto';

import { HttpsError } from 'firebase-functions/v2/https';

import type { HttpResLike } from './compression.js';

export interface RateLimitPolicy {
  readonly bucket: string;
  readonly maxRequests: number;
  readonly windowSeconds: number;
}

/**
 * Default TrustTag rate-limit policies aligned with `docs/06-SECURITY.md`:
 * - T5: Public QR verification (`verifyWarranty`)
 * - T8: Gemini AI assistant (`askAssistant`) protecting free-tier quota
 * - T9: Sensitive auth attempts
 */
export const RATE_LIMIT_POLICIES = Object.freeze({
  publicQr: Object.freeze({ bucket: 'public_qr', maxRequests: 30, windowSeconds: 60 }),
  aiAssistant: Object.freeze({ bucket: 'ai_assistant', maxRequests: 10, windowSeconds: 60 }),
  authAttempt: Object.freeze({ bucket: 'auth_attempt', maxRequests: 5, windowSeconds: 60 }),
  warrantyIssue: Object.freeze({ bucket: 'warranty_issue', maxRequests: 30, windowSeconds: 60 }),
  defaultCallable: Object.freeze({ bucket: 'callable', maxRequests: 60, windowSeconds: 60 }),
}) satisfies Record<string, RateLimitPolicy>;

export interface RateLimitWindowHit {
  readonly count: number;
  readonly resetAtMs: number;
}

export interface RateLimitStore {
  increment(key: string, windowMs: number, nowMs: number): Promise<RateLimitWindowHit>;
}

export interface RateLimitResult {
  readonly allowed: boolean;
  readonly limit: number;
  readonly remaining: number;
  readonly resetAtMs: number;
  readonly retryAfterSeconds: number;
}

export class RateLimitExceededError extends HttpsError {
  readonly retryAfterSeconds: number;

  constructor(retryAfterSeconds: number, bucket: string) {
    super(
      'resource-exhausted',
      `Rate limit exceeded for ${bucket}. Try again in ${retryAfterSeconds} seconds.`,
      { retryAfterSeconds },
    );
    this.name = 'RateLimitExceededError';
    this.retryAfterSeconds = retryAfterSeconds;
  }
}

/**
 * Hashes a rate-limit subject (IP, phone, email, or token) so raw personal
 * identifiers never appear in Redis keys or logs.
 */
export function hashRateLimitSubject(raw: string): string {
  return createHash('sha256').update(raw.trim().toLowerCase(), 'utf8').digest('hex').slice(0, 32);
}

/** Builds a scoped, privacy-safe rate-limit key. */
export function buildRateLimitKey(bucket: string, subject: string, windowIndex: number): string {
  const hashed = hashRateLimitSubject(subject);
  return `tt:rl:${bucket}:${hashed}:${windowIndex}`;
}

interface MemoryBucketEntry {
  count: number;
  resetAtMs: number;
}

/**
 * Bounded in-memory fixed-window store for unit tests and local fallback when
 * Redis is not configured.
 */
export class MemoryRateLimitStore implements RateLimitStore {
  private readonly store = new Map<string, MemoryBucketEntry>();
  private readonly maxKeys: number;

  constructor(maxKeys = 10_000) {
    this.maxKeys = maxKeys;
  }

  async increment(key: string, windowMs: number, nowMs: number): Promise<RateLimitWindowHit> {
    const existing = this.store.get(key);
    if (!existing || nowMs >= existing.resetAtMs) {
      if (this.store.size >= this.maxKeys) {
        this.pruneExpired(nowMs);
        if (this.store.size >= this.maxKeys) {
          const oldestKey = this.store.keys().next().value;
          if (oldestKey !== undefined) this.store.delete(oldestKey);
        }
      }
      const next: MemoryBucketEntry = { count: 1, resetAtMs: nowMs + windowMs };
      this.store.set(key, next);
      return next;
    }

    existing.count += 1;
    return { count: existing.count, resetAtMs: existing.resetAtMs };
  }

  private pruneExpired(nowMs: number): void {
    for (const [k, entry] of this.store.entries()) {
      if (nowMs >= entry.resetAtMs) {
        this.store.delete(k);
      }
    }
  }

  clear(): void {
    this.store.clear();
  }
}

/** Minimal Redis subset required for atomic fixed-window rate limiting. */
export interface RedisRateLimitLike {
  incr(key: string): Promise<number>;
  pexpire(key: string, milliseconds: number): Promise<number>;
}

/**
 * Distributed Redis-backed rate-limit store. Uses `INCR` and sets `PEXPIRE` on
 * the first hit of each window. Fails open on transient Redis errors so a cache
 * outage never locks out legitimate users.
 */
export class RedisRateLimitStore implements RateLimitStore {
  private readonly redis: RedisRateLimitLike;

  constructor(redis: RedisRateLimitLike) {
    this.redis = redis;
  }

  async increment(key: string, windowMs: number, nowMs: number): Promise<RateLimitWindowHit> {
    const resetAtMs = (Math.floor(nowMs / windowMs) + 1) * windowMs;
    try {
      const count = await this.redis.incr(key);
      if (count === 1) {
        await this.redis.pexpire(key, windowMs);
      }
      return { count, resetAtMs };
    } catch {
      // Fail open on Redis connectivity error (caller remains protected by auth/App Check).
      return { count: 1, resetAtMs };
    }
  }
}

/**
 * Evaluates a single request against `policy` for `subject` using `store`.
 * Uses an injectable `nowMs` clock for deterministic tests.
 */
export async function checkRateLimit(
  store: RateLimitStore,
  policy: RateLimitPolicy,
  subject: string,
  nowMs: number = Date.now(),
): Promise<RateLimitResult> {
  if (policy.maxRequests <= 0 || policy.windowSeconds <= 0) {
    throw new Error('Rate limit policy maxRequests and windowSeconds must be positive');
  }
  const cleanSubject = subject.trim();
  if (cleanSubject.length === 0) {
    throw new Error('Rate limit subject must be non-empty');
  }

  const windowMs = policy.windowSeconds * 1000;
  const windowIndex = Math.floor(nowMs / windowMs);
  const key = buildRateLimitKey(policy.bucket, cleanSubject, windowIndex);
  const hit = await store.increment(key, windowMs, nowMs);

  const allowed = hit.count <= policy.maxRequests;
  const remaining = Math.max(0, policy.maxRequests - hit.count);
  const retryAfterSeconds = allowed
    ? 0
    : Math.max(1, Math.ceil((hit.resetAtMs - nowMs) / 1000));

  return {
    allowed,
    limit: policy.maxRequests,
    remaining,
    resetAtMs: hit.resetAtMs,
    retryAfterSeconds,
  };
}

/** Throws `RateLimitExceededError` (HTTP 429 / `resource-exhausted`) when blocked. */
export async function enforceRateLimit(
  store: RateLimitStore,
  policy: RateLimitPolicy,
  subject: string,
  nowMs: number = Date.now(),
): Promise<RateLimitResult> {
  const result = await checkRateLimit(store, policy, subject, nowMs);
  if (!result.allowed) {
    throw new RateLimitExceededError(result.retryAfterSeconds, policy.bucket);
  }
  return result;
}

/** Writes standard rate-limit headers (including `Retry-After` when throttled). */
export function applyRateLimitHeaders(
  res: Pick<HttpResLike, 'setHeader'>,
  result: RateLimitResult,
): void {
  res.setHeader('X-RateLimit-Limit', String(result.limit));
  res.setHeader('X-RateLimit-Remaining', String(result.remaining));
  res.setHeader('X-RateLimit-Reset', String(Math.ceil(result.resetAtMs / 1000)));
  if (!result.allowed) {
    res.setHeader('Retry-After', String(result.retryAfterSeconds));
  }
}
