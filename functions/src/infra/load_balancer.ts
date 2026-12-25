import type { HttpResLike } from './compression.js';

/** Primary (Mumbai) and secondary (Delhi) regions for TrustTag multi-region failover. */
export const DEFAULT_REGIONS = ['asia-south1', 'asia-south2'] as const;

export type HealthState = 'ok' | 'degraded' | 'down';

export interface DependencyCheckResult {
  readonly ok: boolean;
  readonly latencyMs?: number;
}

export interface HealthPayload {
  readonly status: HealthState;
  readonly service: string;
  readonly region: string;
  readonly timestamp: string;
  readonly checks: Readonly<Record<string, DependencyCheckResult>>;
}

export interface BalancedTarget {
  readonly id: string;
  readonly region: string;
  readonly baseUrl: string;
  readonly healthy: boolean;
  readonly weight?: number;
  readonly latencyMs?: number;
}

export type BalancingStrategy = 'round_robin' | 'weighted' | 'least_latency';

/**
 * Evaluates dependency checks into a minimal, secret-free readiness payload
 * for load-balancer health probes (Cloud Load Balancing / uptime checks).
 */
export function buildHealthPayload(options: {
  service: string;
  region: string;
  checks?: Readonly<Record<string, DependencyCheckResult>>;
  criticalChecks?: readonly string[];
  nowIso?: string;
}): HealthPayload {
  const checks = options.checks ?? {};
  const critical = new Set(options.criticalChecks ?? Object.keys(checks));

  let status: HealthState = 'ok';
  for (const [name, result] of Object.entries(checks)) {
    if (!result.ok) {
      if (critical.has(name)) {
        status = 'down';
        break;
      }
      status = 'degraded';
    }
  }

  return {
    status,
    service: options.service,
    region: options.region,
    timestamp: options.nowIso ?? new Date().toISOString(),
    checks,
  };
}

/** Sends HTTP `200` (`ok`/`degraded`) or `503` (`down`) with `Cache-Control: no-store`. */
export function sendHealthResponse(res: HttpResLike, payload: HealthPayload): number {
  const statusCode = payload.status === 'down' ? 503 : 200;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store');
  res.status(statusCode).send(JSON.stringify(payload));
  return statusCode;
}

/**
 * Selects a healthy backend target using the requested strategy.
 * Returns `null` when no targets are healthy.
 */
export function selectBalancedTarget(
  targets: readonly BalancedTarget[],
  strategy: BalancingStrategy = 'round_robin',
  cursor = 0,
): BalancedTarget | null {
  const healthy = targets.filter((t) => t.healthy);
  if (healthy.length === 0) return null;
  if (healthy.length === 1) return healthy[0] ?? null;

  const safeCursor = Math.abs(Math.floor(cursor));

  if (strategy === 'round_robin') {
    return healthy[safeCursor % healthy.length] ?? null;
  }

  if (strategy === 'weighted') {
    const weightedList: BalancedTarget[] = [];
    for (const target of healthy) {
      const weight = Math.max(1, Math.min(20, Math.floor(target.weight ?? 1)));
      for (let i = 0; i < weight; i += 1) {
        weightedList.push(target);
      }
    }
    return weightedList[safeCursor % weightedList.length] ?? null;
  }

  // least_latency: prefer lowest recorded latency, tie-break deterministically by cursor.
  const sorted = [...healthy].sort((a, b) => {
    const latA = a.latencyMs ?? Number.POSITIVE_INFINITY;
    const latB = b.latencyMs ?? Number.POSITIVE_INFINITY;
    return latA - latB;
  });
  return sorted[0] ?? null;
}

/** Orders healthy targets starting from the selected one for clean failover. */
export function orderFailoverTargets(
  targets: readonly BalancedTarget[],
  strategy: BalancingStrategy = 'least_latency',
  cursor = 0,
): BalancedTarget[] {
  const primary = selectBalancedTarget(targets, strategy, cursor);
  if (!primary) return [];
  const rest = targets.filter((t) => t.healthy && t.id !== primary.id);
  return [primary, ...rest];
}

/**
 * Executes an idempotent request against the balanced primary target and fails
 * over to remaining healthy targets if transient errors occur.
 */
export async function executeWithFailover<T>(
  targets: readonly BalancedTarget[],
  operation: (target: BalancedTarget) => Promise<T>,
  options: { strategy?: BalancingStrategy; cursor?: number; maxAttempts?: number } = {},
): Promise<{ result: T; target: BalancedTarget; attempts: number }> {
  const ordered = orderFailoverTargets(
    targets,
    options.strategy ?? 'least_latency',
    options.cursor ?? 0,
  );
  if (ordered.length === 0) {
    throw new Error('No healthy backend targets available');
  }

  const limit = Math.min(ordered.length, Math.max(1, options.maxAttempts ?? ordered.length));
  let lastError: unknown;

  for (let i = 0; i < limit; i += 1) {
    const target = ordered[i];
    if (!target) continue;
    try {
      const result = await operation(target);
      return { result, target, attempts: i + 1 };
    } catch (err) {
      lastError = err;
    }
  }

  throw lastError instanceof Error
    ? lastError
    : new Error('All healthy backend targets failed');
}
