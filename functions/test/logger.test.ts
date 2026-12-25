import { describe, expect, it } from 'vitest';

import {
  createStructuredLogger,
  sanitizeLogValue,
  type StructuredLogEntry,
} from '../src/infra/logger.js';

describe('createStructuredLogger', () => {
  it('emits Cloud Logging JSON entries with correlation context and respects minLevel', () => {
    const entries: StructuredLogEntry[] = [];
    const lines: string[] = [];
    const logger = createStructuredLogger({
      service: 'trusttag-api',
      minLevel: 'INFO',
      nowIso: () => '2026-12-25T12:00:00.000Z',
      sink: (line, entry) => {
        lines.push(line);
        entries.push(entry);
      },
    }).child({ requestId: 'req-42', uid: 'ret-1', role: 'retailer' });

    logger.debug('debug_ignored', 'should not emit');
    logger.info('warranty_issued', 'Warranty issued', { warrantyId: 'wt-1', durationMs: 43.7 });

    expect(entries).toHaveLength(1);
    expect(JSON.parse(lines[0] ?? '{}')).toEqual({
      severity: 'INFO',
      timestamp: '2026-12-25T12:00:00.000Z',
      service: 'trusttag-api',
      event: 'warranty_issued',
      message: 'Warranty issued',
      requestId: 'req-42',
      uid: 'ret-1',
      role: 'retailer',
      durationMs: 44,
      meta: { warrantyId: 'wt-1' },
    });
  });

  it('redacts sensitive fields, phone numbers, and API keys across message, meta, and errors', () => {
    const entries: StructuredLogEntry[] = [];
    const logger = createStructuredLogger({
      service: 'trusttag-api',
      nowIso: () => '2026-12-25T12:00:00.000Z',
      sink: (_line, entry) => entries.push(entry),
    });

    logger.error(
      'issuance_failed',
      'Failed for +91 9876543210 with key AIzaSyDummyExampleKeyForTesting123456',
      {
        phone: '+919876543210',
        prompt: 'full untrusted prompt',
        nested: {
          email: 'user@example.com',
          authorization: 'Bearer secret.jwt.token',
          safeCount: 3,
        },
        error: new Error('upstream rediss://default:pass123@host:6379 refused'),
      },
    );

    const entry = entries[0];
    const serialized = JSON.stringify(entry);
    expect(serialized).not.toContain('9876543210');
    expect(serialized).not.toContain('AIzaSyDummyExampleKeyForTesting123456');
    expect(serialized).not.toContain('full untrusted prompt');
    expect(serialized).not.toContain('user@example.com');
    expect(serialized).not.toContain('pass123');
    expect(serialized).not.toContain('secret.jwt.token');
    expect(entry?.meta?.nested).toEqual({
      email: '[REDACTED]',
      authorization: '[REDACTED]',
      safeCount: 3,
    });
    expect(entry?.error?.name).toBe('Error');
  });

  it('truncates excessively deep objects in sanitizeLogValue', () => {
    const deep = { a: { b: { c: { d: { e: { f: { g: 'leaf' } } } } } } };
    expect(JSON.stringify(sanitizeLogValue(deep))).toContain('[TRUNCATED]');
  });
});
