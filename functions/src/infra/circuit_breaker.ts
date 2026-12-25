import { HttpsError } from 'firebase-functions/v2/https';

export type CircuitState = 'closed' | 'open' | 'half_open';

export interface CircuitBreakerOptions {
  /** Friendly identifier for diagnostics/errors (e.g. `'gemini_api'`). */
  readonly name: string;
  /** Consecutive upstream failures needed to trip from `closed` to `open`. */
  readonly failureThreshold?: number;
  /** Cooldown (ms) spent `open` before allowing a `half_open` canary probe. */
  readonly resetTimeoutMs?: number;
  /** Consecutive successes required in `half_open` to return to `closed`. */
  readonly successThreshold?: number;
  /** Optional filter so 4xx/validation errors never trip the breaker. */
  readonly shouldTrip?: (error: unknown) => boolean;
  /** Injectable clock for deterministic unit tests. */
  readonly now?: () => number;
}

export interface CircuitBreakerSnapshot {
  readonly name: string;
  readonly state: CircuitState;
  readonly consecutiveFailures: number;
  readonly consecutiveSuccesses: number;
  readonly openedAtMs: number | null;
  readonly totalOpenRejections: number;
}

export const DEFAULT_BREAKER_CONFIGS = Object.freeze({
  geminiApi: Object.freeze({
    name: 'gemini_api',
    failureThreshold: 3,
    resetTimeoutMs: 30_000,
    successThreshold: 2,
  }),
  redisCache: Object.freeze({
    name: 'redis_cache',
    failureThreshold: 5,
    resetTimeoutMs: 15_000,
    successThreshold: 1,
  }),
  notifications: Object.freeze({
    name: 'notifications',
    failureThreshold: 5,
    resetTimeoutMs: 60_000,
    successThreshold: 2,
  }),
});

export class CircuitOpenError extends HttpsError {
  readonly breakerName: string;
  readonly retryAfterMs: number;

  constructor(breakerName: string, retryAfterMs: number) {
    const seconds = Math.max(1, Math.ceil(retryAfterMs / 1000));
    super(
      'unavailable',
      `Service "${breakerName}" is temporarily unavailable. Retry in ${seconds}s.`,
      { breakerName, retryAfterMs },
    );
    this.name = 'CircuitOpenError';
    this.breakerName = breakerName;
    this.retryAfterMs = retryAfterMs;
  }
}

/**
 * Three-state circuit breaker (`closed` -> `open` -> `half_open` -> `closed`)
 * preventing cascading failures when external dependencies degrade or stall.
 */
export class CircuitBreaker {
  readonly name: string;
  private readonly failureThreshold: number;
  private readonly resetTimeoutMs: number;
  private readonly successThreshold: number;
  private readonly shouldTrip: (error: unknown) => boolean;
  private readonly now: () => number;

  private state: CircuitState = 'closed';
  private consecutiveFailures = 0;
  private consecutiveSuccesses = 0;
  private openedAtMs: number | null = null;
  private probeInFlight = false;
  private totalOpenRejections = 0;

  constructor(options: CircuitBreakerOptions) {
    const failureThreshold = options.failureThreshold ?? 5;
    const resetTimeoutMs = options.resetTimeoutMs ?? 30_000;
    const successThreshold = options.successThreshold ?? 1;

    if (failureThreshold < 1) throw new Error('failureThreshold must be >= 1');
    if (resetTimeoutMs < 1) throw new Error('resetTimeoutMs must be >= 1');
    if (successThreshold < 1) throw new Error('successThreshold must be >= 1');

    this.name = options.name;
    this.failureThreshold = failureThreshold;
    this.resetTimeoutMs = resetTimeoutMs;
    this.successThreshold = successThreshold;
    this.shouldTrip = options.shouldTrip ?? (() => true);
    this.now = options.now ?? (() => Date.now());
  }

  /** Current effective state, promoting `open` -> `half_open` after cooldown. */
  getState(): CircuitState {
    if (
      this.state === 'open' &&
      this.openedAtMs !== null &&
      this.now() - this.openedAtMs >= this.resetTimeoutMs
    ) {
      this.state = 'half_open';
      this.consecutiveSuccesses = 0;
      this.probeInFlight = false;
    }
    return this.state;
  }

  getSnapshot(): CircuitBreakerSnapshot {
    return {
      name: this.name,
      state: this.getState(),
      consecutiveFailures: this.consecutiveFailures,
      consecutiveSuccesses: this.consecutiveSuccesses,
      openedAtMs: this.openedAtMs,
      totalOpenRejections: this.totalOpenRejections,
    };
  }

  /** Resets the breaker back to `closed`. */
  reset(): void {
    this.state = 'closed';
    this.consecutiveFailures = 0;
    this.consecutiveSuccesses = 0;
    this.openedAtMs = null;
    this.probeInFlight = false;
  }

  /**
   * Executes `operation` guarded by the circuit breaker.
   * When open (or while a half-open probe is already in flight), invokes
   * `fallback` if provided, otherwise throws `CircuitOpenError`.
   */
  async execute<T>(
    operation: () => Promise<T>,
    fallback?: (error: CircuitOpenError) => T | Promise<T>,
  ): Promise<T> {
    const current = this.getState();

    if (current === 'open' || (current === 'half_open' && this.probeInFlight)) {
      this.totalOpenRejections += 1;
      const elapsed = this.openedAtMs !== null ? this.now() - this.openedAtMs : 0;
      const retryAfterMs = Math.max(0, this.resetTimeoutMs - elapsed);
      const err = new CircuitOpenError(this.name, retryAfterMs);
      if (fallback) return fallback(err);
      throw err;
    }

    const isProbe = current === 'half_open';
    if (isProbe) {
      this.probeInFlight = true;
    }

    try {
      const result = await operation();
      this.onSuccess(isProbe);
      return result;
    } catch (err) {
      if (this.shouldTrip(err)) {
        this.onFailure(isProbe);
      }
      throw err;
    } finally {
      if (isProbe) {
        this.probeInFlight = false;
      }
    }
  }

  private onSuccess(wasProbe: boolean): void {
    this.consecutiveFailures = 0;
    if (!wasProbe) return;

    this.consecutiveSuccesses += 1;
    if (this.consecutiveSuccesses >= this.successThreshold) {
      this.reset();
    }
  }

  private onFailure(wasProbe: boolean): void {
    this.consecutiveSuccesses = 0;
    if (wasProbe) {
      this.tripOpen();
      return;
    }
    this.consecutiveFailures += 1;
    if (this.consecutiveFailures >= this.failureThreshold) {
      this.tripOpen();
    }
  }

  private tripOpen(): void {
    this.state = 'open';
    this.openedAtMs = this.now();
    this.probeInFlight = false;
  }
}
