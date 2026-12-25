import { describe, expect, it } from 'vitest';

import { createStructuredLogger, type StructuredLogEntry } from '../src/infra/logger.js';
import {
  InMemorySpanExporter,
  StructuredLogSpanExporter,
  Tracer,
  cloudTraceResource,
  formatTraceparent,
  parseTraceparent,
} from '../src/infra/tracing.js';

describe('W3C traceparent helpers', () => {
  it('parses valid traceparent headers and formats round-trip identically', () => {
    const header = '00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01';
    const ctx = parseTraceparent(header);
    expect(ctx).toEqual({
      traceId: '4bf92f3577b34da6a3ce929d0e0e4736',
      spanId: '00f067aa0ba902b7',
      traceFlags: 1,
    });
    if (!ctx) throw new Error('expected valid trace context');
    expect(formatTraceparent(ctx)).toBe(header);
    expect(cloudTraceResource('trusttag-prod', ctx.traceId)).toBe(
      'projects/trusttag-prod/traces/4bf92f3577b34da6a3ce929d0e0e4736',
    );
  });

  it('rejects malformed, version ff, and all-zero trace/span IDs', () => {
    expect(parseTraceparent(undefined)).toBeNull();
    expect(parseTraceparent('not-a-traceparent')).toBeNull();
    expect(parseTraceparent('ff-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01')).toBeNull();
    expect(parseTraceparent('00-00000000000000000000000000000000-00f067aa0ba902b7-01')).toBeNull();
    expect(parseTraceparent('00-4bf92f3577b34da6a3ce929d0e0e4736-0000000000000000-01')).toBeNull();
  });
});

describe('Tracer / withSpan / exporters', () => {
  it('propagates parent-child trace context, measures duration, and sanitizes sensitive attributes', async () => {
    let clock = 1_000;
    const exporter = new InMemorySpanExporter();
    const tracer = new Tracer({
      serviceName: 'trusttag-api',
      exporter,
      nowMs: () => clock,
    });

    const parentCtx = parseTraceparent('00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01');
    if (!parentCtx) throw new Error('expected valid parent context');

    await tracer.withSpan(
      'issueWarranty',
      async (root) => {
        clock += 15;
        root.setAttribute('phone', '+919876543210');
        root.setAttribute('warrantyId', 'wt-99');

        await tracer.withSpan(
          'firestore.checkSerial',
          async () => {
            clock += 25;
          },
          { kind: 'CLIENT', parent: root.context },
        );
        clock += 10;
      },
      { kind: 'SERVER', parent: parentCtx },
    );

    expect(exporter.spans).toHaveLength(2);
    const child = exporter.spans[0];
    const root = exporter.spans[1];
    if (!child || !root) throw new Error('expected recorded spans');

    expect(child.traceId).toBe(parentCtx.traceId);
    expect(child.parentSpanId).toBe(root.spanId);
    expect(child.durationMs).toBe(25);
    expect(child.status).toBe('OK');

    expect(root.traceId).toBe(parentCtx.traceId);
    expect(root.parentSpanId).toBe(parentCtx.spanId);
    expect(root.durationMs).toBe(50);
    expect(root.attributes['phone']).toBe('[REDACTED]');
    expect(root.attributes['warrantyId']).toBe('wt-99');
    expect(root.attributes['service.name']).toBe('trusttag-api');
  });

  it('records sanitized exceptions and exports error spans through StructuredLogSpanExporter', async () => {
    const entries: StructuredLogEntry[] = [];
    const logger = createStructuredLogger({
      service: 'trusttag-api',
      sink: (_line, entry) => entries.push(entry),
    });
    const tracer = new Tracer({
      serviceName: 'trusttag-api',
      exporter: new StructuredLogSpanExporter(logger),
    });

    await expect(
      tracer.withSpan('askAssistant', async () => {
        throw new Error('Gemini failed with AIzaSyDummyExampleKeyForTesting123456');
      }),
    ).rejects.toThrow(/Gemini failed/);

    expect(entries).toHaveLength(1);
    expect(entries[0]?.severity).toBe('ERROR');
    expect(JSON.stringify(entries[0])).not.toContain('AIzaSyDummyExampleKeyForTesting123456');
    expect(JSON.stringify(entries[0])).toContain('[REDACTED]');
  });
});
