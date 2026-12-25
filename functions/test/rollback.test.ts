import { describe, expect, it, vi } from 'vitest';

import {
  buildCloudRunRollbackCommand,
  evaluateHealthWindow,
  runCanaryWithAutoRollback,
  type HealthMetricsSample,
} from '../src/infra/rollback.js';

const healthy: HealthMetricsSample = {
  totalRequests: 100,
  errorCount: 1,
  p95LatencyMs: 320,
  recordedAtMs: 1_000,
};

const highErrors: HealthMetricsSample = {
  totalRequests: 100,
  errorCount: 12,
  p95LatencyMs: 400,
  recordedAtMs: 2_000,
};

const highLatency: HealthMetricsSample = {
  totalRequests: 100,
  errorCount: 0,
  p95LatencyMs: 4_100,
  recordedAtMs: 3_000,
};

const lowTraffic: HealthMetricsSample = {
  totalRequests: 3,
  errorCount: 3,
  p95LatencyMs: 9_000,
  recordedAtMs: 4_000,
};

describe('evaluateHealthWindow', () => {
  it('holds on low traffic and single breach, rolls back on consecutive breaches, resets on healthy', () => {
    expect(evaluateHealthWindow(lowTraffic, 0).action).toBe('hold');

    const firstBreach = evaluateHealthWindow(highErrors, 0);
    expect(firstBreach.action).toBe('hold');
    expect(firstBreach.reasons).toEqual(['error_rate_exceeded']);
    expect(firstBreach.consecutiveBreachCount).toBe(1);

    const secondBreach = evaluateHealthWindow(highLatency, firstBreach.consecutiveBreachCount);
    expect(secondBreach.action).toBe('rollback');
    expect(secondBreach.reasons).toEqual(['latency_exceeded']);
    expect(secondBreach.consecutiveBreachCount).toBe(2);

    const recovered = evaluateHealthWindow(healthy, firstBreach.consecutiveBreachCount);
    expect(recovered.action).toBe('promote');
    expect(recovered.consecutiveBreachCount).toBe(0);
  });
});

describe('runCanaryWithAutoRollback', () => {
  it('rolls back automatically to previousRevision on consecutive SLO breaches', async () => {
    const executeRollback = vi.fn().mockResolvedValue(undefined);
    const result = await runCanaryWithAutoRollback({
      currentRevision: 'trusttag-api-00012',
      previousRevision: 'trusttag-api-00011',
      samples: [healthy, highErrors, highLatency],
      executeRollback,
    });

    expect(result.status).toBe('rolled_back');
    expect(result.activeRevision).toBe('trusttag-api-00011');
    expect(result.rolledBackFrom).toBe('trusttag-api-00012');
    expect(result.checksRun).toBe(3);
    expect(executeRollback).toHaveBeenCalledTimes(1);
    expect(executeRollback.mock.calls[0]?.[0]).toBe('trusttag-api-00011');
  });

  it('promotes healthy releases and returns alert_only when no previous revision exists', async () => {
    const executeRollback = vi.fn().mockResolvedValue(undefined);
    const promoted = await runCanaryWithAutoRollback({
      currentRevision: 'rev-2',
      previousRevision: 'rev-1',
      samples: [highErrors, healthy],
      executeRollback,
    });
    expect(promoted.status).toBe('promoted');
    expect(executeRollback).not.toHaveBeenCalled();

    const alertOnly = await runCanaryWithAutoRollback({
      currentRevision: 'rev-1',
      samples: [highErrors, highErrors],
      executeRollback,
    });
    expect(alertOnly.status).toBe('alert_only');
    expect(executeRollback).not.toHaveBeenCalled();

    const inconclusive = await runCanaryWithAutoRollback({
      currentRevision: 'rev-2',
      previousRevision: 'rev-1',
      samples: [lowTraffic],
      executeRollback,
    });
    expect(inconclusive.status).toBe('inconclusive');
  });
});

describe('buildCloudRunRollbackCommand', () => {
  it('builds a safe traffic-shift command and rejects shell injection characters', () => {
    const cmd = buildCloudRunRollbackCommand({
      projectId: 'trusttag-prod',
      service: 'trusttag-api',
      region: 'asia-south1',
      targetRevision: 'trusttag-api-00011',
    });
    expect(cmd).toBe(
      'gcloud run services update-traffic trusttag-api --to-revisions=trusttag-api-00011=100 --region=asia-south1 --project=trusttag-prod',
    );

    expect(() =>
      buildCloudRunRollbackCommand({
        projectId: 'trusttag-prod; rm -rf /',
        service: 'trusttag-api',
        region: 'asia-south1',
        targetRevision: 'rev-1',
      }),
    ).toThrow(/projectId/i);
  });
});
