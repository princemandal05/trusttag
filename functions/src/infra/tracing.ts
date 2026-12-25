import { randomBytes } from 'node:crypto';

import { sanitizeLogValue, type StructuredLogger } from './logger.js';

export const TRACEPARENT_HEADER = 'traceparent';

export type SpanKind = 'INTERNAL' | 'SERVER' | 'CLIENT' | 'PRODUCER' | 'CONSUMER';
export type SpanStatusCode = 'UNSET' | 'OK' | 'ERROR';

export interface TraceContext {
  readonly traceId: string;
  readonly spanId: string;
  readonly traceFlags: number;
}

export interface RecordedSpan {
  readonly traceId: string;
  readonly spanId: string;
  readonly parentSpanId?: string;
  readonly name: string;
  readonly kind: SpanKind;
  readonly startTimeMs: number;
  readonly endTimeMs: number;
  readonly durationMs: number;
  readonly status: SpanStatusCode;
  readonly statusMessage?: string;
  readonly attributes: Readonly<Record<string, unknown>>;
  readonly events: ReadonlyArray<{
    readonly name: string;
    readonly timeMs: number;
    readonly attributes?: Readonly<Record<string, unknown>>;
  }>;
}

export interface SpanExporter {
  export(span: RecordedSpan): void;
}

const TRACEPARENT_PATTERN = /^([0-9a-f]{2})-([0-9a-f]{32})-([0-9a-f]{16})-([0-9a-f]{2})$/;
const ALL_ZERO_TRACE_ID = '00000000000000000000000000000000';
const ALL_ZERO_SPAN_ID = '0000000000000000';

/** Generates a 16-byte (32 hex char) W3C / OpenTelemetry trace ID. */
export function generateTraceId(): string {
  return randomBytes(16).toString('hex');
}

/** Generates an 8-byte (16 hex char) W3C / OpenTelemetry span ID. */
export function generateSpanId(): string {
  return randomBytes(8).toString('hex');
}

/**
 * Parses a W3C Trace Context `traceparent` header
 * (`00-<traceId>-<spanId>-<flags>`). Returns `null` when absent or invalid.
 */
export function parseTraceparent(header: string | undefined): TraceContext | null {
  if (!header) return null;
  const match = TRACEPARENT_PATTERN.exec(header.trim().toLowerCase());
  if (!match) return null;

  const version = match[1];
  const traceId = match[2];
  const spanId = match[3];
  const flagsHex = match[4];

  if (!version || version === 'ff' || !traceId || !spanId || !flagsHex) return null;
  if (traceId === ALL_ZERO_TRACE_ID || spanId === ALL_ZERO_SPAN_ID) return null;

  return {
    traceId,
    spanId,
    traceFlags: Number.parseInt(flagsHex, 16),
  };
}

/** Formats a `TraceContext` as a W3C `traceparent` header string. */
export function formatTraceparent(context: TraceContext): string {
  const flags = (context.traceFlags & 0xff).toString(16).padStart(2, '0');
  return `00-${context.traceId}-${context.spanId}-${flags}`;
}

/** Formats the Google Cloud Logging trace correlation field. */
export function cloudTraceResource(projectId: string, traceId: string): string {
  return `projects/${projectId}/traces/${traceId}`;
}

/** In-memory span exporter for unit tests and local debugging. */
export class InMemorySpanExporter implements SpanExporter {
  readonly spans: RecordedSpan[] = [];

  export(span: RecordedSpan): void {
    this.spans.push(span);
  }

  clear(): void {
    this.spans.length = 0;
  }
}

/** Emits completed OpenTelemetry-shaped spans through the structured JSON logger. */
export class StructuredLogSpanExporter implements SpanExporter {
  private readonly logger: StructuredLogger;

  constructor(logger: StructuredLogger) {
    this.logger = logger;
  }

  export(span: RecordedSpan): void {
    const level = span.status === 'ERROR' ? 'error' : 'info';
    this.logger[level]('otel_span', span.name, {
      durationMs: span.durationMs,
      traceId: span.traceId,
      spanId: span.spanId,
      ...(span.parentSpanId !== undefined ? { parentSpanId: span.parentSpanId } : {}),
      kind: span.kind,
      status: span.status,
      ...(span.statusMessage !== undefined ? { statusMessage: span.statusMessage } : {}),
      attributes: span.attributes,
      ...(span.events.length > 0 ? { events: span.events } : {}),
    });
  }
}

export interface SpanOptions {
  readonly kind?: SpanKind;
  readonly parent?: TraceContext;
  readonly attributes?: Record<string, unknown>;
}

export interface Span {
  readonly context: TraceContext;
  readonly parentSpanId?: string;
  setAttribute(key: string, value: unknown): void;
  addEvent(name: string, attributes?: Record<string, unknown>): void;
  setStatus(code: SpanStatusCode, message?: string): void;
  recordException(error: unknown): void;
  end(): RecordedSpan;
}

/**
 * Lightweight OpenTelemetry-compatible tracer using W3C Trace Context IDs and
 * automatic PII/secret sanitization on every span attribute and exception.
 */
export class Tracer {
  readonly serviceName: string;
  private readonly exporter: SpanExporter;
  private readonly nowMs: () => number;

  constructor(options: {
    serviceName: string;
    exporter: SpanExporter;
    nowMs?: () => number;
  }) {
    this.serviceName = options.serviceName;
    this.exporter = options.exporter;
    this.nowMs = options.nowMs ?? (() => Date.now());
  }

  startSpan(name: string, options: SpanOptions = {}): Span {
    const traceId = options.parent?.traceId ?? generateTraceId();
    const spanId = generateSpanId();
    const parentSpanId = options.parent?.spanId;
    const traceFlags = options.parent?.traceFlags ?? 1;
    const kind = options.kind ?? 'INTERNAL';
    const startTimeMs = this.nowMs();

    const attributes: Record<string, unknown> = {
      'service.name': this.serviceName,
    };
    if (options.attributes) {
      const clean = sanitizeLogValue(options.attributes) as Record<string, unknown>;
      Object.assign(attributes, clean);
    }

    const events: Array<{
      readonly name: string;
      readonly timeMs: number;
      readonly attributes?: Readonly<Record<string, unknown>>;
    }> = [];

    let status: SpanStatusCode = 'UNSET';
    let statusMessage: string | undefined;
    let ended = false;
    let finishedSpan: RecordedSpan | undefined;

    const context: TraceContext = { traceId, spanId, traceFlags };

    return {
      context,
      ...(parentSpanId !== undefined ? { parentSpanId } : {}),
      setAttribute(key: string, value: unknown): void {
        if (ended) return;
        const wrapped = sanitizeLogValue({ [key]: value }) as Record<string, unknown>;
        attributes[key] = wrapped[key];
      },
      addEvent(eventName: string, eventAttrs?: Record<string, unknown>): void {
        if (ended) return;
        events.push({
          name: eventName,
          timeMs: nowTime(),
          ...(eventAttrs
            ? { attributes: sanitizeLogValue(eventAttrs) as Record<string, unknown> }
            : {}),
        });
      },
      setStatus(code: SpanStatusCode, message?: string): void {
        if (ended) return;
        status = code;
        if (message !== undefined) {
          statusMessage = String(sanitizeLogValue(message));
        }
      },
      recordException(error: unknown): void {
        if (ended) return;
        const err = error instanceof Error ? error : new Error(String(error));
        events.push({
          name: 'exception',
          timeMs: nowTime(),
          attributes: {
            'exception.type': err.name,
            'exception.message': String(sanitizeLogValue(err.message)),
          },
        });
        status = 'ERROR';
        statusMessage = String(sanitizeLogValue(err.message));
      },
      end: (): RecordedSpan => {
        if (ended && finishedSpan) return finishedSpan;
        ended = true;
        const endTimeMs = this.nowMs();
        finishedSpan = {
          traceId,
          spanId,
          ...(parentSpanId !== undefined ? { parentSpanId } : {}),
          name,
          kind,
          startTimeMs,
          endTimeMs,
          durationMs: Math.max(0, endTimeMs - startTimeMs),
          status,
          ...(statusMessage !== undefined ? { statusMessage } : {}),
          attributes: Object.freeze({ ...attributes }),
          events: Object.freeze([...events]),
        };
        this.exporter.export(finishedSpan);
        return finishedSpan;
      },
    };

    function nowTime(): number {
      return Date.now();
    }
  }

  /** Runs an async callback inside a managed span, capturing duration and errors automatically. */
  async withSpan<T>(
    name: string,
    fn: (span: Span) => Promise<T>,
    options: SpanOptions = {},
  ): Promise<T> {
    const span = this.startSpan(name, options);
    try {
      const result = await fn(span);
      span.setStatus('OK');
      return result;
    } catch (err) {
      span.recordException(err);
      throw err;
    } finally {
      span.end();
    }
  }
}
