import { describe, expect, it, vi } from 'vitest';

import {
  CircuitBreaker,
  CircuitOpenError,
  DEFAULT_BREAKER_CONFIGS,
} from '../src/infra/circuit_breaker.js';

describe('CircuitBreaker', () => {
  it('trips open after failureThreshold, fails fast with fallback, then closes after half_open probes', async () => {
    let nowMs = 1_000_000;
    const breaker = new CircuitBreaker({
      name: 'gemini_api',
      failureThreshold: 2,
      resetTimeoutMs: 10_000,
      successThreshold: 2,
      now: () => nowMs,
    });

    const failing = vi.fn().mockRejectedValue(new Error('503 upstream error'));
    await expect(breaker.execute(failing)).rejects.toThrow('503');
    expect(breaker.getState()).toBe('closed');

    await expect(breaker.execute(failing)).rejects.toThrow('503');
    expect(breaker.getState()).toBe('open');

    // Fails fast without calling upstream while open
    await expect(breaker.execute(failing)).rejects.toBeInstanceOf(CircuitOpenError);
    expect(failing).toHaveBeenCalledTimes(2);
    expect(breaker.getSnapshot().totalOpenRejections).toBe(1);

    // Fallback avoids throwing when open
    const fallbackResult = await breaker.execute(failing, () => 'cached-fallback');
    expect(fallbackResult).toBe('cached-fallback');
    expect(failing).toHaveBeenCalledTimes(2);

    // Advance past cooldown -> half_open
    nowMs += 10_000;
    expect(breaker.getState()).toBe('half_open');

    // First probe succeeds, needs 2 consecutive successes to close
    await expect(breaker.execute(async () => 'ok-1')).resolves.toBe('ok-1');
    expect(breaker.getState()).toBe('half_open');

    await expect(breaker.execute(async () => 'ok-2')).resolves.toBe('ok-2');
    expect(breaker.getState()).toBe('closed');
    expect(breaker.getSnapshot().consecutiveFailures).toBe(0);
  });

  it('re-opens immediately if a half_open probe fails', async () => {
    let nowMs = 2_000_000;
    const breaker = new CircuitBreaker({
      name: 'redis_cache',
      failureThreshold: 1,
      resetTimeoutMs: 5_000,
      successThreshold: 1,
      now: () => nowMs,
    });

    await expect(breaker.execute(async () => {
      throw new Error('timeout');
    })).rejects.toThrow('timeout');
    expect(breaker.getState()).toBe('open');

    nowMs += 5_000;
    expect(breaker.getState()).toBe('half_open');

    await expect(breaker.execute(async () => {
      throw new Error('still down');
    })).rejects.toThrow('still down');
    expect(breaker.getState()).toBe('open');
  });

  it('ignores non-tripping errors when shouldTrip returns false', async () => {
    const breaker = new CircuitBreaker({
      ...DEFAULT_BREAKER_CONFIGS.geminiApi,
      failureThreshold: 1,
      shouldTrip: (err) => !(err instanceof Error && err.message.startsWith('VALIDATION')),
    });

    await expect(breaker.execute(async () => {
      throw new Error('VALIDATION: bad prompt');
    })).rejects.toThrow('VALIDATION');
    expect(breaker.getState()).toBe('closed');

    breaker.reset();
    expect(breaker.getState()).toBe('closed');
  });

  it('rejects invalid constructor thresholds', () => {
    expect(() => new CircuitBreaker({ name: 'bad', failureThreshold: 0 })).toThrow();
    expect(() => new CircuitBreaker({ name: 'bad', resetTimeoutMs: 0 })).toThrow();
    expect(() => new CircuitBreaker({ name: 'bad', successThreshold: 0 })).toThrow();
  });
});
