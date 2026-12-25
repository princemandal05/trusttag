import { randomUUID } from 'node:crypto';

import { extractAuthContext, type AuthContext, type BusinessStatus, type CallableAuthLike } from './rbac.js';

export type CacheBackendKind = 'redis' | 'memory';
export type RateLimitBackendKind = 'redis' | 'memory';
export type JobQueueBackendKind = 'firestore' | 'cloud_tasks' | 'memory';

export interface StatelessStoreSelection {
  readonly cache: CacheBackendKind;
  readonly rateLimiter: RateLimitBackendKind;
  readonly jobQueue: JobQueueBackendKind;
}

export interface StatelessReadinessResult {
  readonly ok: boolean;
  readonly violations: readonly string[];
}

export interface StatelessRequestContext {
  readonly requestId: string;
  readonly startedAtMs: number;
  readonly auth?: AuthContext;
}

const SAFE_REQUEST_ID = /^[A-Za-z0-9._-]{1,64}$/;

/** Returns true when running in a deployed production Cloud Functions runtime. */
export function isProductionRuntime(env: NodeJS.ProcessEnv = process.env): boolean {
  return env['NODE_ENV'] === 'production' || Boolean(env['K_SERVICE']);
}

/**
 * Checks that horizontally scaled production runtimes never rely on
 * per-instance in-memory state for caching, rate limiting, or job queues.
 */
export function checkStatelessReadiness(
  stores: StatelessStoreSelection,
  env: NodeJS.ProcessEnv = process.env,
): StatelessReadinessResult {
  if (!isProductionRuntime(env)) {
    return { ok: true, violations: [] };
  }

  const violations: string[] = [];
  if (stores.cache === 'memory') {
    violations.push('Cache backend must use Redis in production (not in-memory).');
  }
  if (stores.rateLimiter === 'memory') {
    violations.push('Rate limiter must use Redis in production (not in-memory).');
  }
  if (stores.jobQueue === 'memory') {
    violations.push('Job queue must use Firestore or Cloud Tasks in production (not in-memory).');
  }

  return { ok: violations.length === 0, violations };
}

/** Throws if production startup tries to use non-shared in-memory stores. */
export function assertStatelessProduction(
  stores: StatelessStoreSelection,
  env: NodeJS.ProcessEnv = process.env,
): void {
  const result = checkStatelessReadiness(stores, env);
  if (!result.ok) {
    throw new Error(`Stateless production check failed:\n${result.violations.join('\n')}`);
  }
}

/**
 * Builds an immutable per-request context from Firebase ID token claims and
 * an optional incoming `X-Request-Id`. No server-side session memory is kept.
 */
export function createStatelessRequestContext(options: {
  requestId?: string;
  auth?: CallableAuthLike | null;
  verifiedBusinessStatus?: BusinessStatus;
  nowMs?: number;
} = {}): StatelessRequestContext {
  const candidateId = options.requestId?.trim();
  const requestId =
    candidateId && SAFE_REQUEST_ID.test(candidateId) ? candidateId : randomUUID();

  const auth =
    options.auth !== undefined
      ? extractAuthContext(options.auth, options.verifiedBusinessStatus)
      : undefined;

  return Object.freeze({
    requestId,
    startedAtMs: options.nowMs ?? Date.now(),
    ...(auth !== undefined ? { auth } : {}),
  });
}
