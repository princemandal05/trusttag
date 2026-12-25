import { createHash } from 'node:crypto';

import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';

export const IDEMPOTENCY_HEADER = 'Idempotency-Key';
/** Default retention window (24 hours) for completed idempotent responses. */
export const DEFAULT_IDEMPOTENCY_TTL_SECONDS = 24 * 60 * 60;

/** Validates client-supplied idempotency keys (e.g. UUIDv4 or deterministic token). */
export const idempotencyKeySchema = z
  .string()
  .trim()
  .min(8, 'Idempotency key must be at least 8 characters')
  .max(128, 'Idempotency key must not exceed 128 characters')
  .regex(/^[A-Za-z0-9._:-]+$/, 'Idempotency key contains disallowed characters');

export type IdempotencyStatus = 'in_progress' | 'completed';

export interface IdempotencyRecord<T = unknown> {
  readonly key: string;
  readonly fingerprint: string;
  readonly status: IdempotencyStatus;
  readonly response?: T;
  readonly createdAtMs: number;
  readonly expiresAtMs: number;
}

export type ReserveOutcome<T> =
  | { readonly acquired: true }
  | { readonly acquired: false; readonly record: IdempotencyRecord<T> };

export interface IdempotencyStore {
  reserve<T>(
    scopedKey: string,
    fingerprint: string,
    ttlSeconds: number,
    nowMs: number,
  ): Promise<ReserveOutcome<T>>;
  complete<T>(
    scopedKey: string,
    fingerprint: string,
    response: T,
    ttlSeconds: number,
    nowMs: number,
  ): Promise<void>;
  release(scopedKey: string): Promise<void>;
}

export class IdempotencyConflictError extends HttpsError {
  constructor(code: 'already-exists' | 'aborted', message: string) {
    super(code, message);
    this.name = 'IdempotencyConflictError';
  }
}

function canonicalize(value: unknown): unknown {
  if (value === null || typeof value !== 'object') {
    return value;
  }
  if (Array.isArray(value)) {
    return value.map(canonicalize);
  }
  const sorted: Record<string, unknown> = {};
  for (const key of Object.keys(value as Record<string, unknown>).sort()) {
    sorted[key] = canonicalize((value as Record<string, unknown>)[key]);
  }
  return sorted;
}

/** Deterministic SHA-256 fingerprint independent of object key order. */
export function computePayloadFingerprint(payload: unknown): string {
  const json = JSON.stringify(canonicalize(payload ?? null));
  return createHash('sha256').update(json, 'utf8').digest('hex');
}

/** Builds a scoped, privacy-safe storage key (`tt:idem:<scope>:<hash>`). */
export function buildIdempotencyStorageKey(scope: string, key: string): string {
  const hash = createHash('sha256').update(`${scope}:${key}`, 'utf8').digest('hex').slice(0, 32);
  return `tt:idem:${scope}:${hash}`;
}

/**
 * In-memory idempotency store for unit tests and local runs.
 * Production deployments should back `IdempotencyStore` with Firestore
 * transactions or Redis `SET NX EX`.
 */
export class MemoryIdempotencyStore implements IdempotencyStore {
  private readonly records = new Map<string, IdempotencyRecord>();

  async reserve<T>(
    scopedKey: string,
    fingerprint: string,
    ttlSeconds: number,
    nowMs: number,
  ): Promise<ReserveOutcome<T>> {
    const existing = this.records.get(scopedKey);
    if (existing && nowMs < existing.expiresAtMs) {
      return { acquired: false, record: existing as IdempotencyRecord<T> };
    }

    this.records.set(scopedKey, {
      key: scopedKey,
      fingerprint,
      status: 'in_progress',
      createdAtMs: nowMs,
      expiresAtMs: nowMs + ttlSeconds * 1000,
    });
    return { acquired: true };
  }

  async complete<T>(
    scopedKey: string,
    fingerprint: string,
    response: T,
    ttlSeconds: number,
    nowMs: number,
  ): Promise<void> {
    this.records.set(scopedKey, {
      key: scopedKey,
      fingerprint,
      status: 'completed',
      response: structuredClone(response),
      createdAtMs: nowMs,
      expiresAtMs: nowMs + ttlSeconds * 1000,
    });
  }

  async release(scopedKey: string): Promise<void> {
    this.records.delete(scopedKey);
  }
}

export interface IdempotentExecutionResult<T> {
  readonly value: T;
  readonly replayed: boolean;
}

/**
 * Guarantees at-most-once side effects for critical writes (renewals `T11`,
 * warranty issuance, claim submission). Replays return the saved result;
 * reusing a key with a different payload throws `already-exists`.
 */
export async function executeIdempotent<T>(
  store: IdempotencyStore,
  options: {
    scope: string;
    key: string;
    payload: unknown;
    ttlSeconds?: number;
    nowMs?: number;
  },
  operation: () => Promise<T>,
): Promise<IdempotentExecutionResult<T>> {
  const cleanKey = idempotencyKeySchema.parse(options.key);
  const ttlSeconds = options.ttlSeconds ?? DEFAULT_IDEMPOTENCY_TTL_SECONDS;
  const nowMs = options.nowMs ?? Date.now();
  const scopedKey = buildIdempotencyStorageKey(options.scope, cleanKey);
  const fingerprint = computePayloadFingerprint(options.payload);

  const reservation = await store.reserve<T>(scopedKey, fingerprint, ttlSeconds, nowMs);
  if (!reservation.acquired) {
    const existing = reservation.record;
    if (existing.fingerprint !== fingerprint) {
      throw new IdempotencyConflictError(
        'already-exists',
        'Idempotency key was already used with a different request payload.',
      );
    }
    if (existing.status === 'in_progress') {
      throw new IdempotencyConflictError(
        'aborted',
        'A request with this idempotency key is already in progress.',
      );
    }
    return { value: structuredClone(existing.response as T), replayed: true };
  }

  try {
    const value = await operation();
    await store.complete(scopedKey, fingerprint, value, ttlSeconds, nowMs);
    return { value, replayed: false };
  } catch (err) {
    await store.release(scopedKey);
    throw err;
  }
}
