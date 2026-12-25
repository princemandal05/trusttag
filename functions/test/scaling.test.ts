import { describe, expect, it } from 'vitest';

import {
  DEFAULT_COUNTER_SHARDS,
  DEFAULT_REGION,
  HARD_MAX_CONCURRENCY,
  HARD_MAX_INSTANCES,
  SCALING_PROFILES,
  buildCounterShardId,
  buildGlobalScalingOptions,
  estimateMaxParallelRequests,
  pickCounterShardId,
  sumCounterShards,
} from '../src/infra/scaling.js';

describe('SCALING_PROFILES', () => {
  it('ensures every multi-concurrent profile allocates cpu >= 1 and stays bounded', () => {
    for (const [name, profile] of Object.entries(SCALING_PROFILES)) {
      if (profile.concurrency > 1) {
        expect(profile.cpu, `${name} requires cpu >= 1`).toBeGreaterThanOrEqual(1);
      }
      expect(profile.minInstances).toBeLessThanOrEqual(profile.maxInstances);
      expect(profile.maxInstances).toBeLessThanOrEqual(HARD_MAX_INSTANCES);
      expect(profile.concurrency).toBeLessThanOrEqual(HARD_MAX_CONCURRENCY);
    }

    expect(estimateMaxParallelRequests(SCALING_PROFILES.publicRead)).toBe(800);
    expect(estimateMaxParallelRequests(SCALING_PROFILES.scheduledJob)).toBe(1);
  });
});

describe('buildGlobalScalingOptions', () => {
  it('returns bounded defaults and clamps env overrides safely', () => {
    const defaults = buildGlobalScalingOptions({});
    expect(defaults).toMatchObject({
      region: DEFAULT_REGION,
      minInstances: 0,
      maxInstances: 10,
      concurrency: 80,
      cpu: 1,
    });

    const clamped = buildGlobalScalingOptions({
      FUNCTION_REGION: 'us-central1',
      FUNCTIONS_MAX_INSTANCES: '999',
      FUNCTIONS_MIN_INSTANCES: '100',
      FUNCTIONS_CONCURRENCY: '9999',
    });
    expect(clamped).toMatchObject({
      region: 'us-central1',
      maxInstances: HARD_MAX_INSTANCES,
      minInstances: HARD_MAX_INSTANCES,
      concurrency: HARD_MAX_CONCURRENCY,
    });

    // minInstances cannot exceed maxInstances
    const boundedMin = buildGlobalScalingOptions({
      FUNCTIONS_MAX_INSTANCES: '4',
      FUNCTIONS_MIN_INSTANCES: '9',
      FUNCTIONS_CONCURRENCY: '0',
    });
    expect(boundedMin.minInstances).toBe(4);
    expect(boundedMin.concurrency).toBe(80);
  });
});

describe('distributed counter sharding', () => {
  it('spreads writes across bounded shard IDs and sums shard values cleanly', () => {
    expect(buildCounterShardId('warranties_issued', 0)).toBe('warranties_issued__shard_0');
    expect(pickCounterShardId('warranties_issued', DEFAULT_COUNTER_SHARDS, 0)).toBe(
      'warranties_issued__shard_0',
    );
    expect(pickCounterShardId('warranties_issued', DEFAULT_COUNTER_SHARDS, 0.99)).toBe(
      'warranties_issued__shard_9',
    );
    expect(sumCounterShards([12, 7, 25, Number.NaN, 6])).toBe(50);

    expect(() => buildCounterShardId('', 0)).toThrow(/non-empty/i);
    expect(() => buildCounterShardId('m', -1)).toThrow(/non-negative/i);
    expect(() => pickCounterShardId('m', 0)).toThrow(/numShards/i);
  });
});
