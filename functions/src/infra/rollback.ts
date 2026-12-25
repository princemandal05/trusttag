export interface RollbackThresholds {
  /** Maximum acceptable error ratio (0..1), e.g. 0.05 = 5%. */
  readonly maxErrorRate: number;
  /** Maximum acceptable p95 request latency in milliseconds. */
  readonly maxP95LatencyMs: number;
  /** Minimum requests required before a window can trigger a rollback. */
  readonly minSampleRequests: number;
  /** Consecutive failing windows required to prevent false-positive rollbacks. */
  readonly consecutiveBreaches: number;
}

export const DEFAULT_ROLLBACK_THRESHOLDS: Readonly<RollbackThresholds> = Object.freeze({
  maxErrorRate: 0.05,
  maxP95LatencyMs: 2_500,
  minSampleRequests: 20,
  consecutiveBreaches: 2,
});

export interface HealthMetricsSample {
  readonly totalRequests: number;
  readonly errorCount: number;
  readonly p95LatencyMs: number;
  readonly recordedAtMs: number;
}

export type RollbackReason = 'error_rate_exceeded' | 'latency_exceeded';

export interface RollbackEvaluation {
  readonly action: 'promote' | 'hold' | 'rollback';
  readonly errorRate: number;
  readonly p95LatencyMs: number;
  readonly reasons: readonly RollbackReason[];
  readonly consecutiveBreachCount: number;
}

export interface CanaryRollbackResult {
  readonly status: 'promoted' | 'rolled_back' | 'alert_only' | 'inconclusive';
  readonly activeRevision: string;
  readonly rolledBackFrom?: string;
  readonly checksRun: number;
  readonly lastEvaluation: RollbackEvaluation | null;
}

const SAFE_GCP_IDENTIFIER = /^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$/;

/**
 * Evaluates a single post-deploy health window against SLO thresholds.
 * Samples below `minSampleRequests` return `hold` so low traffic never triggers
 * noisy rollbacks.
 */
export function evaluateHealthWindow(
  sample: HealthMetricsSample,
  previousConsecutiveBreaches = 0,
  thresholds: RollbackThresholds = DEFAULT_ROLLBACK_THRESHOLDS,
): RollbackEvaluation {
  if (sample.totalRequests < thresholds.minSampleRequests) {
    return {
      action: 'hold',
      errorRate: sample.totalRequests > 0 ? sample.errorCount / sample.totalRequests : 0,
      p95LatencyMs: sample.p95LatencyMs,
      reasons: [],
      consecutiveBreachCount: previousConsecutiveBreaches,
    };
  }

  const errorRate = Math.min(1, Math.max(0, sample.errorCount / sample.totalRequests));
  const reasons: RollbackReason[] = [];

  if (errorRate > thresholds.maxErrorRate) {
    reasons.push('error_rate_exceeded');
  }
  if (sample.p95LatencyMs > thresholds.maxP95LatencyMs) {
    reasons.push('latency_exceeded');
  }

  if (reasons.length === 0) {
    return {
      action: 'promote',
      errorRate,
      p95LatencyMs: sample.p95LatencyMs,
      reasons: [],
      consecutiveBreachCount: 0,
    };
  }

  const nextBreaches = previousConsecutiveBreaches + 1;
  return {
    action: nextBreaches >= thresholds.consecutiveBreaches ? 'rollback' : 'hold',
    errorRate,
    p95LatencyMs: sample.p95LatencyMs,
    reasons,
    consecutiveBreachCount: nextBreaches,
  };
}

/**
 * Monitors sequential post-deploy health windows and automatically invokes
 * `executeRollback(previousRevision, evaluation)` once consecutive SLO breaches
 * occur. Never executes cloud commands by itself.
 */
export async function runCanaryWithAutoRollback(options: {
  currentRevision: string;
  previousRevision?: string;
  samples: readonly HealthMetricsSample[];
  thresholds?: RollbackThresholds;
  executeRollback: (targetRevision: string, evaluation: RollbackEvaluation) => Promise<void>;
}): Promise<CanaryRollbackResult> {
  const thresholds = options.thresholds ?? DEFAULT_ROLLBACK_THRESHOLDS;
  let consecutiveBreaches = 0;
  let lastEvaluation: RollbackEvaluation | null = null;
  let checksRun = 0;

  for (const sample of options.samples) {
    checksRun += 1;
    const evaluation = evaluateHealthWindow(sample, consecutiveBreaches, thresholds);
    consecutiveBreaches = evaluation.consecutiveBreachCount;
    lastEvaluation = evaluation;

    if (evaluation.action === 'rollback') {
      if (!options.previousRevision) {
        return {
          status: 'alert_only',
          activeRevision: options.currentRevision,
          checksRun,
          lastEvaluation: evaluation,
        };
      }
      await options.executeRollback(options.previousRevision, evaluation);
      return {
        status: 'rolled_back',
        activeRevision: options.previousRevision,
        rolledBackFrom: options.currentRevision,
        checksRun,
        lastEvaluation: evaluation,
      };
    }
  }

  if (lastEvaluation?.action === 'promote') {
    return {
      status: 'promoted',
      activeRevision: options.currentRevision,
      checksRun,
      lastEvaluation,
    };
  }

  return {
    status: 'inconclusive',
    activeRevision: options.currentRevision,
    checksRun,
    lastEvaluation,
  };
}

/**
 * Formats a safe Cloud Run traffic-shift rollback command string for CI/CD.
 * Validates identifiers strictly to prevent command injection.
 */
export function buildCloudRunRollbackCommand(params: {
  projectId: string;
  service: string;
  region: string;
  targetRevision: string;
}): string {
  for (const [label, value] of Object.entries(params)) {
    if (!SAFE_GCP_IDENTIFIER.test(value)) {
      throw new Error(`Invalid ${label} for rollback command`);
    }
  }

  return `gcloud run services update-traffic ${params.service} --to-revisions=${params.targetRevision}=100 --region=${params.region} --project=${params.projectId}`;
}
