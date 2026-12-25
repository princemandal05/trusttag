import { describe, expect, it } from 'vitest';

import {
  API_TIMEOUTS_MS,
  ApiTimeoutError,
  createTimeoutSignal,
  withTimeout,
} from '../src/infra/timeout.js';

describe('API timeout utilities', () => {
  it('resolves promptly and leaves signal unaborted when operation finishes in time', async () => {
    let observedSignal: AbortSignal | undefined;
    const result = await withTimeout(
      async (signal) => {
        observedSignal = signal;
        return 'ok';
      },
      200,
      'public_qr',
    );

    expect(result).toBe('ok');
    expect(observedSignal?.aborted).toBe(false);
  });

  it('rejects with deadline-exceeded ApiTimeoutError and aborts signal on timeout', async () => {
    let aborted = false;
    await expect(
      withTimeout(
        (signal) =>
          new Promise<string>((_resolve, reject) => {
            signal.addEventListener('abort', () => {
              aborted = true;
              reject(signal.reason);
            });
          }),
        30,
        'gemini_ask',
      ),
    ).rejects.toSatisfy(
      (err: unknown) =>
        err instanceof ApiTimeoutError &&
        err.code === 'deadline-exceeded' &&
        err.operation === 'gemini_ask' &&
        err.timeoutMs === 30,
    );
    expect(aborted).toBe(true);
  });

  it('validates positive timeoutMs and supports standalone createTimeoutSignal', async () => {
    await expect(withTimeout(async () => 'x', 0)).rejects.toThrow(/positive/i);
    expect(() => createTimeoutSignal(-5)).toThrow(/positive/i);

    const handle = createTimeoutSignal(25);
    expect(handle.signal.aborted).toBe(false);
    await new Promise((r) => setTimeout(r, 40));
    expect(handle.signal.aborted).toBe(true);
    handle.clear();

    expect(API_TIMEOUTS_MS.redisOp).toBeLessThan(API_TIMEOUTS_MS.publicRead);
    expect(API_TIMEOUTS_MS.publicRead).toBeLessThan(API_TIMEOUTS_MS.aiAssistant);
  });
});
