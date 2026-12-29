import { FieldValue, type Firestore } from 'firebase-admin/firestore';

import type { Role } from '../infra/rbac.js';
import { sanitizeLogValue } from '../infra/logger.js';

export interface AuditLogInput {
  readonly actorUid: string;
  readonly actorRole: Role | 'system' | 'unverified';
  readonly action: string;
  readonly subjectType: string;
  readonly subjectId: string;
  /** IDs and non-PII status metadata only. Never pass phones, emails, or prompts. */
  readonly meta?: Record<string, unknown>;
}

export interface AuditWriter {
  write(entry: AuditLogInput): Promise<void>;
}

/** Creates a Firestore-backed audit writer targeting `auditLogs/{logId}`. */
export function createFirestoreAuditWriter(db: Firestore): AuditWriter {
  return {
    async write(entry: AuditLogInput): Promise<void> {
      const sanitizedMeta = entry.meta
        ? (sanitizeLogValue(entry.meta) as Record<string, unknown>)
        : {};
      await db.collection('auditLogs').add({
        actorUid: entry.actorUid,
        actorRole: entry.actorRole,
        action: entry.action,
        subjectType: entry.subjectType,
        subjectId: entry.subjectId,
        at: FieldValue.serverTimestamp(),
        meta: sanitizedMeta,
      });
    },
  };
}
