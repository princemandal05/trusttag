import { z } from 'zod';

/** Authoritative TrustTag Firestore collections mirrored from `firestore.rules`. */
export const BACKUP_COLLECTIONS = [
  'users',
  'manufacturers',
  'retailers',
  'authorisations',
  'products',
  'policies',
  'plans',
  'warranties',
  'renewals',
  'claims',
  'explanations',
  'workflowRuns',
  'notifications',
  'auditLogs',
  'flags',
  'serialRegistry',
  'pendingLinks',
] as const;

export const DEFAULT_BACKUP_SCHEDULE = 'every day 02:00';
export const DEFAULT_BACKUP_TIMEZONE = 'Asia/Kolkata';
export const DEFAULT_BACKUP_RETENTION_DAYS = 30;
export const DEFAULT_MIN_KEEP_BACKUPS = 3;
export const DEFAULT_BACKUP_PREFIX = 'backups/firestore';

export const backupConfigSchema = z
  .object({
    projectId: z.string().trim().min(6).max(63).regex(/^[a-z][a-z0-9-]*[a-z0-9]$/),
    bucket: z
      .string()
      .trim()
      .min(3)
      .max(63)
      .regex(/^[a-z0-9][a-z0-9._-]*[a-z0-9]$/),
    prefix: z
      .string()
      .trim()
      .min(1)
      .max(120)
      .regex(/^[A-Za-z0-9/_-]+$/)
      .refine((p) => !p.includes('..') && !p.startsWith('/') && !p.endsWith('/'), {
        message: 'Backup prefix must be a relative path without traversal or leading/trailing slashes',
      })
      .default(DEFAULT_BACKUP_PREFIX),
    schedule: z.string().trim().min(3).default(DEFAULT_BACKUP_SCHEDULE),
    timeZone: z.string().trim().min(1).default(DEFAULT_BACKUP_TIMEZONE),
    retentionDays: z.number().int().min(1).max(365).default(DEFAULT_BACKUP_RETENTION_DAYS),
    minKeepCount: z.number().int().min(1).max(30).default(DEFAULT_MIN_KEEP_BACKUPS),
    collectionIds: z.array(z.string().trim().min(1)).min(1).default([...BACKUP_COLLECTIONS]),
  })
  .strict();

export type BackupConfig = z.infer<typeof backupConfigSchema>;

export interface BackupEntry {
  readonly prefix: string;
  readonly createdAtMs: number;
}

export interface FirestoreExportRequest {
  readonly name: string;
  readonly outputUriPrefix: string;
  readonly collectionIds: readonly string[];
}

function pad2(value: number): string {
  return String(value).padStart(2, '0');
}

/**
 * Generates a deterministic, date-partitioned Cloud Storage export URI:
 * `gs://<bucket>/<prefix>/YYYY/MM/DD/export-YYYYMMDDTHHMMSSZ`.
 */
export function buildBackupOutputUri(
  bucket: string,
  now: Date,
  prefix: string = DEFAULT_BACKUP_PREFIX,
): string {
  const cleanBucket = bucket.trim();
  const cleanPrefix = prefix.trim().replace(/^\/+|\/+$/g, '');
  if (!/^[a-z0-9][a-z0-9._-]*[a-z0-9]$/.test(cleanBucket)) {
    throw new Error('Invalid GCS bucket name');
  }
  if (!cleanPrefix || cleanPrefix.includes('..')) {
    throw new Error('Invalid backup prefix');
  }

  const y = now.getUTCFullYear();
  const m = pad2(now.getUTCMonth() + 1);
  const d = pad2(now.getUTCDate());
  const hh = pad2(now.getUTCHours());
  const mm = pad2(now.getUTCMinutes());
  const ss = pad2(now.getUTCSeconds());

  return `gs://${cleanBucket}/${cleanPrefix}/${y}/${m}/${d}/export-${y}${m}${d}T${hh}${mm}${ss}Z`;
}

/**
 * Builds the payload for Google Cloud Firestore Admin `exportDocuments`.
 * Callers run this inside a scheduled Cloud Function using IAM permissions;
 * no credentials are embedded in code.
 */
export function buildFirestoreExportRequest(
  rawConfig: z.input<typeof backupConfigSchema>,
  now: Date = new Date(),
): FirestoreExportRequest {
  const config = backupConfigSchema.parse(rawConfig);
  return {
    name: `projects/${config.projectId}/databases/(default)`,
    outputUriPrefix: buildBackupOutputUri(config.bucket, now, config.prefix),
    collectionIds: [...config.collectionIds],
  };
}

/**
 * Identifies backup prefixes eligible for retention cleanup while always
 * preserving the newest `minKeepCount` backups as a safety floor.
 */
export function findExpiredBackups(
  entries: readonly BackupEntry[],
  retentionDays: number = DEFAULT_BACKUP_RETENTION_DAYS,
  nowMs: number = Date.now(),
  minKeepCount: number = DEFAULT_MIN_KEEP_BACKUPS,
): BackupEntry[] {
  if (retentionDays < 1) {
    throw new Error('retentionDays must be >= 1');
  }
  if (minKeepCount < 1) {
    throw new Error('minKeepCount must be >= 1');
  }

  const sortedNewestFirst = [...entries].sort((a, b) => b.createdAtMs - a.createdAtMs);
  const cutoffMs = nowMs - retentionDays * 24 * 60 * 60 * 1000;

  // Never prune any of the newest `minKeepCount` backups even if older than cutoff.
  const candidates = sortedNewestFirst.slice(minKeepCount);
  return candidates.filter((entry) => entry.createdAtMs < cutoffMs);
}
