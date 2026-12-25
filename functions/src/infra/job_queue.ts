import { createHash, randomUUID } from 'node:crypto';

import { z } from 'zod';

import { assertNoInjectionKeys } from './query_guard.js';
import { redactSecrets } from './secrets.js';

/** Heavy / asynchronous TrustTag workloads routed through background job queues. */
export const JOB_TYPES = [
  'expiry_reminder',
  'data_export',
  'invoice_processing',
  'audit_digest',
  'ai_reindex',
  'pending_warranty_link',
] as const;
export type JobType = (typeof JOB_TYPES)[number];

export const JOB_STATUSES = [
  'queued',
  'running',
  'completed',
  'failed',
  'dead_letter',
] as const;
export type JobStatus = (typeof JOB_STATUSES)[number];

export const DEFAULT_MAX_ATTEMPTS = 3;
export const MAX_DELAY_SECONDS = 24 * 60 * 60; // 24 hours
export const BASE_BACKOFF_MS = 5_000;
export const MAX_BACKOFF_MS = 5 * 60 * 1000; // 5 minutes
export const MAX_ERROR_LENGTH = 300;

export const enqueueJobRequestSchema = z
  .object({
    type: z.enum(JOB_TYPES),
    payload: z.record(z.unknown()),
    idempotencyKey: z.string().trim().min(1).max(128).optional(),
    delaySeconds: z.number().int().min(0).max(MAX_DELAY_SECONDS).optional(),
    maxAttempts: z.number().int().min(1).max(10).optional(),
  })
  .strict();

export type EnqueueJobRequest = z.infer<typeof enqueueJobRequestSchema>;

export interface JobRecord<TPayload extends Record<string, unknown> = Record<string, unknown>> {
  readonly id: string;
  readonly type: JobType;
  readonly payload: TPayload;
  status: JobStatus;
  attempts: number;
  readonly maxAttempts: number;
  runAtMs: number;
  readonly createdAtMs: number;
  updatedAtMs: number;
  readonly idempotencyKey?: string;
  lastError?: string;
  lockedBy?: string;
}

export interface JobQueueStore {
  enqueue(request: EnqueueJobRequest, nowMs: number): Promise<JobRecord>;
  claimDue(workerId: string, nowMs: number): Promise<JobRecord | null>;
  complete(jobId: string, nowMs: number): Promise<void>;
  fail(jobId: string, sanitizedError: string, nextRunAtMs: number | null, nowMs: number): Promise<JobStatus>;
  getById(jobId: string): Promise<JobRecord | null>;
}

export type JobHandler = (job: JobRecord) => Promise<void>;
export type JobHandlerMap = Partial<Record<JobType, JobHandler>>;

/** Deterministic exponential backoff capped at `maxMs`. */
export function computeBackoffMs(
  attempts: number,
  baseMs: number = BASE_BACKOFF_MS,
  maxMs: number = MAX_BACKOFF_MS,
): number {
  if (attempts <= 1) return Math.min(baseMs, maxMs);
  const exp = baseMs * 2 ** (attempts - 1);
  return Math.min(exp, maxMs);
}

function makeIdempotentJobId(type: JobType, key: string): string {
  const digest = createHash('sha256').update(`${type}:${key}`, 'utf8').digest('hex').slice(0, 24);
  return `job_${digest}`;
}

function sanitizeJobError(err: unknown): string {
  const raw = err instanceof Error ? err.message : String(err);
  const scrubbed = redactSecrets(raw);
  return scrubbed.length > MAX_ERROR_LENGTH
    ? `${scrubbed.slice(0, MAX_ERROR_LENGTH)}...`
    : scrubbed;
}

/**
 * In-memory job queue implementing `JobQueueStore` for tests and local runs.
 * Swap with a Firestore collection or Cloud Tasks adapter in production.
 */
export class MemoryJobQueueStore implements JobQueueStore {
  private readonly jobs = new Map<string, JobRecord>();

  async enqueue(request: EnqueueJobRequest, nowMs: number): Promise<JobRecord> {
    const id = request.idempotencyKey
      ? makeIdempotentJobId(request.type, request.idempotencyKey)
      : `job_${randomUUID()}`;

    const existing = this.jobs.get(id);
    if (existing) {
      return { ...existing };
    }

    const record: JobRecord = {
      id,
      type: request.type,
      payload: structuredClone(request.payload),
      status: 'queued',
      attempts: 0,
      maxAttempts: request.maxAttempts ?? DEFAULT_MAX_ATTEMPTS,
      runAtMs: nowMs + (request.delaySeconds ?? 0) * 1000,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
      ...(request.idempotencyKey !== undefined
        ? { idempotencyKey: request.idempotencyKey }
        : {}),
    };

    this.jobs.set(id, record);
    return { ...record };
  }

  async claimDue(workerId: string, nowMs: number): Promise<JobRecord | null> {
    let candidate: JobRecord | null = null;
    for (const job of this.jobs.values()) {
      const isRunnable = job.status === 'queued' || job.status === 'failed';
      if (!isRunnable || job.runAtMs > nowMs) continue;
      if (!candidate || job.runAtMs < candidate.runAtMs) {
        candidate = job;
      }
    }
    if (!candidate) return null;

    candidate.status = 'running';
    candidate.attempts += 1;
    candidate.lockedBy = workerId;
    candidate.updatedAtMs = nowMs;
    return { ...candidate };
  }

  async complete(jobId: string, nowMs: number): Promise<void> {
    const job = this.jobs.get(jobId);
    if (!job) return;
    job.status = 'completed';
    delete job.lockedBy;
    delete job.lastError;
    job.updatedAtMs = nowMs;
  }

  async fail(
    jobId: string,
    sanitizedError: string,
    nextRunAtMs: number | null,
    nowMs: number,
  ): Promise<JobStatus> {
    const job = this.jobs.get(jobId);
    if (!job) return 'dead_letter';

    const shouldDeadLetter = nextRunAtMs === null || job.attempts >= job.maxAttempts;
    job.status = shouldDeadLetter ? 'dead_letter' : 'failed';
    job.lastError = sanitizedError;
    delete job.lockedBy;
    if (nextRunAtMs !== null && !shouldDeadLetter) {
      job.runAtMs = nextRunAtMs;
    }
    job.updatedAtMs = nowMs;
    return job.status;
  }

  async getById(jobId: string): Promise<JobRecord | null> {
    const job = this.jobs.get(jobId);
    return job ? { ...job } : null;
  }

  size(): number {
    return this.jobs.size;
  }
}

/** Validates and enqueues a background job (rejecting unsafe payload keys). */
export async function enqueueJob(
  store: JobQueueStore,
  input: unknown,
  nowMs: number = Date.now(),
): Promise<JobRecord> {
  assertNoInjectionKeys(input);
  const validated = enqueueJobRequestSchema.parse(input);
  return store.enqueue(validated, nowMs);
}

export interface ProcessJobOutcome {
  readonly jobId: string;
  readonly type: JobType;
  readonly status: JobStatus;
  readonly attempts: number;
}

/** Claims and executes at most one due job, applying retry backoff or dead-lettering. */
export async function processNextJob(
  store: JobQueueStore,
  handlers: JobHandlerMap,
  options: { workerId?: string; nowMs?: number; baseBackoffMs?: number } = {},
): Promise<ProcessJobOutcome | null> {
  const workerId = options.workerId ?? 'worker-default';
  const nowMs = options.nowMs ?? Date.now();
  const baseBackoffMs = options.baseBackoffMs ?? BASE_BACKOFF_MS;

  const job = await store.claimDue(workerId, nowMs);
  if (!job) return null;

  const handler = handlers[job.type];
  if (!handler) {
    const status = await store.fail(
      job.id,
      `No handler registered for job type "${job.type}"`,
      null,
      nowMs,
    );
    return { jobId: job.id, type: job.type, status, attempts: job.attempts };
  }

  try {
    await handler(job);
    await store.complete(job.id, nowMs);
    return { jobId: job.id, type: job.type, status: 'completed', attempts: job.attempts };
  } catch (err) {
    const sanitized = sanitizeJobError(err);
    const delayMs = computeBackoffMs(job.attempts, baseBackoffMs);
    const nextRunAtMs = job.attempts >= job.maxAttempts ? null : nowMs + delayMs;
    const status = await store.fail(job.id, sanitized, nextRunAtMs, nowMs);
    return { jobId: job.id, type: job.type, status, attempts: job.attempts };
  }
}

/** Drains up to `maxJobs` due jobs per worker invocation to keep execution bounded. */
export async function drainDueJobs(
  store: JobQueueStore,
  handlers: JobHandlerMap,
  options: { maxJobs?: number; workerId?: string; nowMs?: number; baseBackoffMs?: number } = {},
): Promise<ProcessJobOutcome[]> {
  const maxJobs = Math.max(1, options.maxJobs ?? 25);
  const outcomes: ProcessJobOutcome[] = [];

  for (let i = 0; i < maxJobs; i += 1) {
    const result = await processNextJob(store, handlers, options);
    if (!result) break;
    outcomes.push(result);
  }
  return outcomes;
}
