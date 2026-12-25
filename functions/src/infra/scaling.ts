import { setGlobalOptions, type GlobalOptions } from 'firebase-functions/v2/options';

/** Default deployment region (Mumbai) matching TrustTag's primary user base. */
export const DEFAULT_REGION = 'asia-south1';
/** Hard upper bounds preventing runaway billing during traffic spikes or misconfiguration. */
export const HARD_MAX_INSTANCES = 50;
export const HARD_MAX_CONCURRENCY = 250;
/** Default shard count for Firestore distributed counters (>1 write/sec per metric). */
export const DEFAULT_COUNTER_SHARDS = 10;

export interface ScalingProfile extends GlobalOptions {
  readonly minInstances: number;
  readonly maxInstances: number;
  readonly concurrency: number;
  readonly cpu: number;
  readonly memory: '256MiB' | '512MiB' | '1GiB';
  readonly timeoutSeconds: number;
}

/**
 * Per-workload Cloud Run / Firebase Functions v2 horizontal autoscaling profiles.
 *
 * Firebase Functions v2 requires `cpu >= 1` whenever `concurrency > 1`.
 * `minInstances` defaults to `0` to stay free-tier / student-budget friendly.
 */
export const SCALING_PROFILES = Object.freeze({
  publicRead: Object.freeze({
    region: DEFAULT_REGION,
    minInstances: 0,
    maxInstances: 10,
    concurrency: 80,
    cpu: 1,
    memory: '256MiB',
    timeoutSeconds: 15,
  } satisfies ScalingProfile),
  writeTransaction: Object.freeze({
    region: DEFAULT_REGION,
    minInstances: 0,
    maxInstances: 10,
    concurrency: 40,
    cpu: 1,
    memory: '256MiB',
    timeoutSeconds: 30,
  } satisfies ScalingProfile),
  aiAssistant: Object.freeze({
    region: DEFAULT_REGION,
    minInstances: 0,
    maxInstances: 5,
    concurrency: 20,
    cpu: 1,
    memory: '512MiB',
    timeoutSeconds: 60,
  } satisfies ScalingProfile),
  scheduledJob: Object.freeze({
    region: DEFAULT_REGION,
    minInstances: 0,
    maxInstances: 1,
    concurrency: 1,
    cpu: 1,
    memory: '512MiB',
    timeoutSeconds: 120,
  } satisfies ScalingProfile),
});

export type ScalingProfileName = keyof typeof SCALING_PROFILES;

function parseBoundedInt(
  raw: string | undefined,
  fallback: number,
  min: number,
  max: number,
): number {
  if (!raw || raw.trim().length === 0) return fallback;
  const parsed = Number.parseInt(raw.trim(), 10);
  if (!Number.isFinite(parsed) || parsed < min) return fallback;
  return Math.min(parsed, max);
}

/**
 * Builds validated global horizontal-scaling options from environment config
 * with hard caps against accidental unbounded scaling.
 */
export function buildGlobalScalingOptions(
  env: NodeJS.ProcessEnv = process.env,
): ScalingProfile {
  const region = env['FUNCTION_REGION']?.trim() || DEFAULT_REGION;
  const maxInstances = parseBoundedInt(
    env['FUNCTIONS_MAX_INSTANCES'],
    10,
    1,
    HARD_MAX_INSTANCES,
  );
  const rawMin = parseBoundedInt(env['FUNCTIONS_MIN_INSTANCES'], 0, 0, HARD_MAX_INSTANCES);
  const minInstances = Math.min(rawMin, maxInstances);
  const concurrency = parseBoundedInt(
    env['FUNCTIONS_CONCURRENCY'],
    80,
    1,
    HARD_MAX_CONCURRENCY,
  );

  return {
    region,
    minInstances,
    maxInstances,
    concurrency,
    // Firebase Functions v2 enforces cpu >= 1 when concurrency > 1.
    cpu: 1,
    memory: '256MiB',
    timeoutSeconds: 30,
  };
}

/** Applies TrustTag's global horizontal-scaling options in the Functions entrypoint. */
export function applyGlobalScalingOptions(
  env: NodeJS.ProcessEnv = process.env,
): ScalingProfile {
  const options = buildGlobalScalingOptions(env);
  setGlobalOptions(options);
  return options;
}

/** Computes worst-case concurrent in-flight requests supported by a profile. */
export function estimateMaxParallelRequests(
  profile: Pick<ScalingProfile, 'maxInstances' | 'concurrency'>,
): number {
  return profile.maxInstances * profile.concurrency;
}

/** Builds a deterministic Firestore shard document ID for distributed counters. */
export function buildCounterShardId(metric: string, shardIndex: number): string {
  const cleanMetric = metric.trim();
  if (cleanMetric.length === 0) {
    throw new Error('Counter metric name must be non-empty');
  }
  if (!Number.isInteger(shardIndex) || shardIndex < 0) {
    throw new Error('shardIndex must be a non-negative integer');
  }
  return `${cleanMetric}__shard_${shardIndex}`;
}

/**
 * Picks a counter shard document ID so high-throughput writes spread across
 * multiple Firestore documents (avoiding the ~1 write/sec single-doc hotspot).
 */
export function pickCounterShardId(
  metric: string,
  numShards: number = DEFAULT_COUNTER_SHARDS,
  randomValue: number = Math.random(),
): string {
  if (!Number.isInteger(numShards) || numShards < 1) {
    throw new Error('numShards must be an integer >= 1');
  }
  const clamped = Math.max(0, Math.min(0.999999, randomValue));
  const shardIndex = Math.floor(clamped * numShards);
  return buildCounterShardId(metric, shardIndex);
}

/** Sums numeric shard counts into the logical metric total. */
export function sumCounterShards(counts: readonly number[]): number {
  let total = 0;
  for (const count of counts) {
    if (Number.isFinite(count)) total += count;
  }
  return total;
}
