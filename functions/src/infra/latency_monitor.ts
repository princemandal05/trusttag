import { performance } from 'node:perf_hooks';

import type { StructuredLogger } from './logger.js';
import type { HealthMetricsSample } from './rollback.js';

/** Target p95 latency budgets (ms) aligned with TrustTag's rollback SLOs. */
export const DEFAULT_LATENCY_BUDGETS_MS: Readonly<Record<string, number>> = Object.freeze({
  publicRead: 400,
  writeTransaction: 1_000,
  aiAssistant: 5_000,
  default: 2_500,
});

export const DEFAULT_MAX_LATENCY_SAMPLES = 500;

export interface LatencySummary {
  readonly route: string;
  readonly totalRequests: number;
  readonly errorCount: number;
  readonly errorRate: number;
  readonly p50Ms: number;
  readonly p95Ms: number;
  readonly p99Ms: number;
  readonly maxMs: number;
  readonly avgMs: number;
  readonly budgetMs: number;
  readonly sloBreached: boolean;
}

/**
 * Pure nearest-rank percentile computation (0..100).
 * Filters non-finite or negative values and returns `0` when empty.
 */
export function computePercentile(samples: readonly number[], percentile: number): number {
  const valid = samples.filter((v) => Number.isFinite(v) && v >= 0).sort((a, b) => a - b);
  if (valid.length === 0) return 0;

  const clamped = Math.max(0, Math.min(100, percentile));
  const rank = Math.ceil((clamped / 100) * valid.length);
  const index = Math.max(0, Math.min(valid.length - 1, rank - 1));
  return Math.round((valid[index] ?? 0) * 100) / 100;
}

interface RouteWindow {
  readonly samples: number[];
  writeIndex: number;
  totalRequests: number;
  errorCount: number;
  readonly budgetMs: number;
}

/**
 * Bounded per-route latency monitor tracking rolling p50/p95/p99 and error rates.
 * Outputs `HealthMetricsSample` snapshots directly compatible with `rollback.ts`.
 */
export class LatencyWindowMonitor {
  private readonly routes = new Map<string, RouteWindow>();
  private readonly maxSamples: number;
  private readonly budgets: Readonly<Record<string, number>>;

  constructor(options: {
    maxSamples?: number;
    budgets?: Readonly<Record<string, number>>;
  } = {}) {
    const maxSamples = options.maxSamples ?? DEFAULT_MAX_LATENCY_SAMPLES;
    if (!Number.isInteger(maxSamples) || maxSamples < 1) {
      throw new Error('maxSamples must be an integer >= 1');
    }
    this.maxSamples = maxSamples;
    this.budgets = options.budgets ?? DEFAULT_LATENCY_BUDGETS_MS;
  }

  record(route: string, durationMs: number, options: { isError?: boolean; budgetMs?: number } = {}): void {
    const cleanRoute = route.trim();
    if (!cleanRoute) {
      throw new Error('route must be non-empty');
    }
    const safeDuration = Number.isFinite(durationMs) && durationMs >= 0 ? durationMs : 0;

    let window = this.routes.get(cleanRoute);
    if (!window) {
      const budgetMs =
        options.budgetMs ?? this.budgets[cleanRoute] ?? this.budgets['default'] ?? 2_500;
      window = {
        samples: [],
        writeIndex: 0,
        totalRequests: 0,
        errorCount: 0,
        budgetMs,
      };
      this.routes.set(cleanRoute, window);
    }

    if (window.samples.length < this.maxSamples) {
      window.samples.push(safeDuration);
    } else {
      window.samples[window.writeIndex] = safeDuration;
      window.writeIndex = (window.writeIndex + 1) % this.maxSamples;
    }

    window.totalRequests += 1;
    if (options.isError) {
      window.errorCount += 1;
    }
  }

  getSummary(route: string): LatencySummary | null {
    const window = this.routes.get(route.trim());
    if (!window || window.samples.length === 0) return null;

    const sorted = [...window.samples].sort((a, b) => a - b);
    const sum = sorted.reduce((acc, v) => acc + v, 0);
    const p50Ms = computePercentile(sorted, 50);
    const p95Ms = computePercentile(sorted, 95);
    const p99Ms = computePercentile(sorted, 99);
    const maxMs = Math.round((sorted[sorted.length - 1] ?? 0) * 100) / 100;
    const avgMs = Math.round((sum / sorted.length) * 100) / 100;
    const errorRate =
      window.totalRequests > 0 ? window.errorCount / window.totalRequests : 0;

    return {
      route: route.trim(),
      totalRequests: window.totalRequests,
      errorCount: window.errorCount,
      errorRate,
      p50Ms,
      p95Ms,
      p99Ms,
      maxMs,
      avgMs,
      budgetMs: window.budgetMs,
      sloBreached: p95Ms > window.budgetMs,
    };
  }

  /** Converts a route window into the `HealthMetricsSample` consumed by `rollback.ts`. */
  toHealthMetricsSample(route: string, recordedAtMs: number = Date.now()): HealthMetricsSample | null {
    const summary = this.getSummary(route);
    if (!summary) return null;
    return {
      totalRequests: summary.totalRequests,
      errorCount: summary.errorCount,
      p95LatencyMs: summary.p95Ms,
      recordedAtMs,
    };
  }

  getAllSummaries(): LatencySummary[] {
    const result: LatencySummary[] = [];
    for (const route of this.routes.keys()) {
      const summary = this.getSummary(route);
      if (summary) result.push(summary);
    }
    return result;
  }

  reset(route?: string): void {
    if (route !== undefined) {
      this.routes.delete(route.trim());
      return;
    }
    this.routes.clear();
  }
}

/**
 * Measures an async API operation using monotonic `performance.now()`, records
 * latency/error into `monitor`, and logs a structured warning on p95 breach.
 */
export async function measureApiLatency<T>(
  monitor: LatencyWindowMonitor,
  route: string,
  operation: () => Promise<T>,
  options: { logger?: StructuredLogger; budgetMs?: number } = {},
): Promise<T> {
  const start = performance.now();
  let isError = false;
  try {
    return await operation();
  } catch (err) {
    isError = true;
    throw err;
  } finally {
    const durationMs = Math.max(0, performance.now() - start);
    monitor.record(route, durationMs, { isError, budgetMs: options.budgetMs });
    if (options.logger) {
      const summary = monitor.getSummary(route);
      if (summary?.sloBreached) {
        options.logger.warn('p95_latency_breach', `p95 latency exceeded budget for ${route}`, {
          route,
          p95Ms: summary.p95Ms,
          budgetMs: summary.budgetMs,
          totalRequests: summary.totalRequests,
        });
      }
    }
  }
}
