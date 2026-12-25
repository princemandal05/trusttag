import { redactSecrets } from './secrets.js';

/** Severity values aligned with Google Cloud Logging. */
export const LOG_LEVELS = ['DEBUG', 'INFO', 'WARNING', 'ERROR'] as const;
export type LogLevel = (typeof LOG_LEVELS)[number];

const LEVEL_WEIGHT: Readonly<Record<LogLevel, number>> = Object.freeze({
  DEBUG: 10,
  INFO: 20,
  WARNING: 30,
  ERROR: 40,
});

const SENSITIVE_FIELD_NAMES: ReadonlySet<string> = new Set([
  'phone',
  'phonenumber',
  'mobile',
  'email',
  'password',
  'passwd',
  'pepper',
  'otp',
  'token',
  'idtoken',
  'qrToken'.toLowerCase(),
  'secret',
  'apikey',
  'authorization',
  'cookie',
  'set-cookie',
  'prompt',
  'invoice',
  'invoicecontent',
  'address',
]);

// Redact Indian/E.164-style phone numbers inside free-text log strings.
const PHONE_NUMBER_PATTERN = /(?:\+91[\s-]?)?[6-9]\d{4}[\s-]?\d{5}\b/g;

export interface StructuredLogEntry {
  readonly severity: LogLevel;
  readonly timestamp: string;
  readonly service: string;
  readonly event: string;
  readonly message: string;
  readonly requestId?: string;
  readonly uid?: string;
  readonly role?: string;
  readonly durationMs?: number;
  readonly meta?: Record<string, unknown>;
  readonly error?: { readonly name: string; readonly message: string };
}

export type LogSink = (line: string, entry: StructuredLogEntry) => void;

export interface LoggerOptions {
  readonly service: string;
  readonly minLevel?: LogLevel;
  readonly sink?: LogSink;
  readonly baseContext?: {
    readonly requestId?: string;
    readonly uid?: string;
    readonly role?: string;
  };
  readonly nowIso?: () => string;
}

export interface LogMeta {
  readonly durationMs?: number;
  readonly error?: unknown;
  readonly [key: string]: unknown;
}

function scrubString(value: string): string {
  return redactSecrets(value).replace(PHONE_NUMBER_PATTERN, '[PHONE_REDACTED]');
}

/** Recursively removes sensitive PII/secret fields and redacts key/phone patterns. */
export function sanitizeLogValue(value: unknown, depth = 0): unknown {
  if (depth > 5) return '[TRUNCATED]';
  if (value === null || value === undefined) return value;
  if (typeof value === 'string') return scrubString(value);
  if (typeof value === 'number' || typeof value === 'boolean') return value;
  if (Array.isArray(value)) {
    return value.map((item) => sanitizeLogValue(item, depth + 1));
  }
  if (value instanceof Error) {
    return {
      name: value.name,
      message: scrubString(value.message),
    };
  }
  if (typeof value === 'object') {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
      if (SENSITIVE_FIELD_NAMES.has(k.toLowerCase())) {
        out[k] = '[REDACTED]';
      } else {
        out[k] = sanitizeLogValue(v, depth + 1);
      }
    }
    return out;
  }
  return String(value);
}

function defaultSink(line: string, entry: StructuredLogEntry): void {
  if (entry.severity === 'ERROR') {
    process.stderr.write(`${line}\n`);
  } else {
    process.stdout.write(`${line}\n`);
  }
}

export interface StructuredLogger {
  debug(event: string, message: string, meta?: LogMeta): void;
  info(event: string, message: string, meta?: LogMeta): void;
  warn(event: string, message: string, meta?: LogMeta): void;
  error(event: string, message: string, meta?: LogMeta): void;
  child(context: { requestId?: string; uid?: string; role?: string }): StructuredLogger;
}

/**
 * Creates a privacy-safe JSON structured logger aligned with Google Cloud
 * Logging (`severity`, `event`, `requestId`, `durationMs`) and `docs/06` T17.
 */
export function createStructuredLogger(options: LoggerOptions): StructuredLogger {
  const minLevel = options.minLevel ?? 'INFO';
  const sink = options.sink ?? defaultSink;
  const nowIso = options.nowIso ?? (() => new Date().toISOString());
  const baseContext = options.baseContext ?? {};

  const emit = (severity: LogLevel, event: string, message: string, meta?: LogMeta): void => {
    if (LEVEL_WEIGHT[severity] < LEVEL_WEIGHT[minLevel]) return;

    const rest: Record<string, unknown> = {};
    let durationMs: number | undefined;
    let formattedError: { readonly name: string; readonly message: string } | undefined;

    if (meta) {
      for (const [key, val] of Object.entries(meta)) {
        if (key === 'durationMs' && typeof val === 'number' && Number.isFinite(val)) {
          durationMs = Math.max(0, Math.round(val));
        } else if (key === 'error' && val !== undefined) {
          if (val instanceof Error) {
            formattedError = { name: val.name, message: scrubString(val.message) };
          } else {
            formattedError = { name: 'Error', message: scrubString(String(val)) };
          }
        } else if (SENSITIVE_FIELD_NAMES.has(key.toLowerCase())) {
          rest[key] = '[REDACTED]';
        } else {
          rest[key] = sanitizeLogValue(val);
        }
      }
    }

    const entry: StructuredLogEntry = {
      severity,
      timestamp: nowIso(),
      service: options.service,
      event,
      message: scrubString(message),
      ...(baseContext.requestId !== undefined ? { requestId: baseContext.requestId } : {}),
      ...(baseContext.uid !== undefined ? { uid: baseContext.uid } : {}),
      ...(baseContext.role !== undefined ? { role: baseContext.role } : {}),
      ...(durationMs !== undefined ? { durationMs } : {}),
      ...(Object.keys(rest).length > 0 ? { meta: rest } : {}),
      ...(formattedError !== undefined ? { error: formattedError } : {}),
    };

    sink(JSON.stringify(entry), entry);
  };

  return {
    debug: (event, message, meta) => emit('DEBUG', event, message, meta),
    info: (event, message, meta) => emit('INFO', event, message, meta),
    warn: (event, message, meta) => emit('WARNING', event, message, meta),
    error: (event, message, meta) => emit('ERROR', event, message, meta),
    child: (context) =>
      createStructuredLogger({
        ...options,
        baseContext: { ...baseContext, ...context },
      }),
  };
}
