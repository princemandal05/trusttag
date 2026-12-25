import { describe, expect, it } from 'vitest';

import { createStructuredLogger, type StructuredLogEntry } from '../src/infra/logger.js';
import {
  LatencyWindowMonitor,
  computePercentile,
  measureApiLatency,
} from '../src/infra/latency_monitor.js';
import { evaluateHealthWindow } from '../src/infra/rollback.js';

describe('computePercentile', () => {
  it('computes nearest-rank p50/p95/p99 accurately and handles edge cases', () => {
    const values = Array.from({ length: 100 }, (_, i) => i + 1); // 1..100
    expect(computePercentile(values, 50)).toBe(50);
    expect(computePercentile(values, 95)).toBe(95);
    expect(computePercentile(values, 99)).toBe(99);
    expect(computePercentile([], 95)).toBe(0);
    expect(computePercentile([-5, Number.NaN, 42], 95)).toBe(42);
  });
});

describe('LatencyWindowMonitor', () => {
  it('tracks bounded rolling samples, flags p95 SLO breaches, and feeds rollback evaluation', () => {
    const monitor = new LatencyWindowMonitor({
      maxSamples: 20,
      budgets: { publicRead: 200, default: 500 },
    });

    for (let i = 0; i < 18; i += 1) {
      monitor.record('publicRead', 100);
    }
    monitor.record('publicRead', 150);
    monitor.record('publicRead', 450, { isError: true });

    const summary = monitor.getSummary('publicRead');
    expect(summary).not.toBeNull();
    expect(summary?.totalRequests).toBe(20);
    expect(summary?.errorCount).toBe(1);
    expect(summary?.p50Ms).toBe(100);
    expect(summary?.p95Ms).toBe(150);
    expect(summary?.p99Ms).toBe(450);
    expect(summary?.sloBreached).toBe(false);

    // Adding a second slow spike pushes p95 above the 200ms budget and feeds rollback.ts
    monitor.record('publicRead', 600, { isError: true });
    monitor.record('publicRead', 700, { isError: true });
    const breached = monitor.getSummary('publicRead');
    expect(breached?.p95Ms).toBeGreaterThan(200);
    expect(breached?.sloBreached).toBe(true);

    const sample = monitor.toHealthMetricsSample('publicRead', 1_700_000_000_000);
    if (!sample) throw new Error('expected health metrics sample');
    const decision = evaluateHealthWindow(sample, 0, {
      maxErrorRate: 0.05,
      maxP95LatencyMs: 200,
      minSampleRequests: 20,
      consecutiveBreaches: 1,
    });
    expect(decision.action).toBe('rollback');
    expect(decision.reasons).toContain('latency_exceeded');

    monitor.reset('publicRead');
    expect(monitor.getAllSummaries()).toEqual([]);
  });

  it('logs structured WARNING when measureApiLatency exceeds route budget', async () => {
    const entries: StructuredLogEntry[] = [];
    const logger = createStructuredLogger({
      service: 'trusttag-api',
      sink: (_line, entry) => entries.push(entry),
    });
    const monitor = new LatencyWindowMonitor({ budgets: { slowRoute: 1 } });

    await expect(
      measureApiLatency(
        monitor,
        'slowRoute',
        async () => {
          await new Promise((r) => setTimeout(r, 15));
          return 'done';
        },
        { logger },
      ),
    ).resolves.toBe('done');

    expect(entries.some((e) => e.event === 'p95_latency_breach' && e.severity === 'WARNING')).toBe(
      true,
    );
  });
});
