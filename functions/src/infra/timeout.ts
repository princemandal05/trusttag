import { HttpsError } from 'firebase-functions/v2/https';

/**
 * Default TrustTag timeouts (ms). Every value sits comfortably below the
 * matching Cloud Functions `timeoutSeconds` in `scaling.ts` so requests fail
 * cleanly with `deadline-exceeded` instead of hanging until hard kill.
 */
export const API_TIMEOUTS_MS = Object.freeze({
  redisOp: 2_000,
  publicRead: 5_000,
  externalHttp: 8_000,
  writeTransaction: 10_000,
  aiAssistant: 25_000,
});

export type ApiTimeoutName = keyof typeof API_TIMEOUTS_MS;

export class ApiTimeoutError extends HttpsError {
  readonly operation: string;
  readonly timeoutMs: number;

  constructor(operation: string, timeoutMs: number) {
    super('deadline-exceeded', `Operation "${operation}" timed out after ${timeoutMs}ms.`, {
      operation,
      timeoutMs,
    });
    this.name = 'ApiTimeoutError';
    this.operation = operation;
    this.timeoutMs = timeoutMs;
  }
}

/** Creates an `AbortSignal` that aborts after `timeoutMs` with a `clear()` cleanup handle. */
export function createTimeoutSignal(timeoutMs: number): {
  readonly signal: AbortSignal;
  clear(): void;
} {
  if (!Number.isFinite(timeoutMs) || timeoutMs <= 0) {
    throw new Error('timeoutMs must be a positive number');
  }
  const controller = new AbortController();
  const timer = setTimeout(() => {
    controller.abort(new ApiTimeoutError('request', timeoutMs));
  }, timeoutMs);
  if (typeof timer.unref === 'function') {
    timer.unref();
  }

  return {
    signal: controller.signal,
    clear: () => clearTimeout(timer),
  };
}

/**
 * Races an async operation against a hard timeout and provides an `AbortSignal`
 * so cooperative calls (`fetch`, Gemini SDK) cancel promptly on expiration.
 */
export async function withTimeout<T>(
  operation: (signal: AbortSignal) => Promise<T>,
  timeoutMs: number,
  label = 'api_request',
): Promise<T> {
  if (!Number.isFinite(timeoutMs) || timeoutMs <= 0) {
    throw new Error('timeoutMs must be a positive number');
  }

  const controller = new AbortController();
  let timer: ReturnType<typeof setTimeout> | undefined;

  const timeoutPromise = new Promise<never>((_resolve, reject) => {
    timer = setTimeout(() => {
      const err = new ApiTimeoutError(label, timeoutMs);
      controller.abort(err);
      reject(err);
    }, timeoutMs);
    if (typeof timer.unref === 'function') {
      timer.unref();
    }
  });

  try {
    return await Promise.race([operation(controller.signal), timeoutPromise]);
  } finally {
    if (timer !== undefined) {
      clearTimeout(timer);
    }
  }
}
