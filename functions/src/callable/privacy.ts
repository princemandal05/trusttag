import { FieldValue } from 'firebase-admin/firestore';
import { onCall } from 'firebase-functions/v2/https';
import { z } from 'zod';

import { SCALING_PROFILES } from '../infra/scaling.js';
import { runCallablePipeline } from '../middleware/pipeline.js';
import { createFirestoreAuditWriter, type AuditWriter } from '../services/audit.js';
import { getDb } from '../services/firebase.js';

export const exportMyDataSchema = z.object({}).strict();
export const deleteMyDataSchema = z.object({ confirm: z.literal(true) }).strict();

export interface CustomerExportBundle {
  readonly exportedAt: string;
  readonly profile: Record<string, unknown> | null;
  readonly warranties: Array<Record<string, unknown>>;
  readonly renewals: Array<Record<string, unknown>>;
  readonly claims: Array<Record<string, unknown>>;
  readonly notifications: Array<Record<string, unknown>>;
  readonly explanations: Array<Record<string, unknown>>;
}

export interface PrivacyRepo {
  exportCustomerData(uid: string): Promise<CustomerExportBundle>;
  deleteAndAnonymiseCustomer(uid: string): Promise<{ warrantiesAnonymised: number }>;
}

export function createFirestorePrivacyRepo(): PrivacyRepo {
  const db = getDb();

  async function readByField(collection: string, field: string, uid: string) {
    const snap = await db.collection(collection).where(field, '==', uid).get();
    return snap.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
  }

  return {
    async exportCustomerData(uid) {
      const profileSnap = await db.collection('users').doc(uid).get();
      const [warranties, renewals, claims, notifications, explanations] = await Promise.all([
        readByField('warranties', 'customerUid', uid),
        readByField('renewals', 'customerUid', uid),
        readByField('claims', 'customerUid', uid),
        readByField('notifications', 'toUid', uid),
        readByField('explanations', 'customerUid', uid),
      ]);

      return {
        exportedAt: new Date().toISOString(),
        profile: profileSnap.exists ? (profileSnap.data() ?? null) : null,
        warranties,
        renewals,
        claims,
        notifications,
        explanations,
      };
    },

    async deleteAndAnonymiseCustomer(uid) {
      const warrantiesSnap = await db.collection('warranties').where('customerUid', '==', uid).get();
      const batch = db.batch();
      const now = FieldValue.serverTimestamp();

      // Remove personal profile document (auditLogs stay ID-only per docs/03 & DPDP).
      batch.delete(db.collection('users').doc(uid));

      for (const doc of warrantiesSnap.docs) {
        batch.update(doc.ref, {
          customerUid: null,
          customerPhone: '',
          updatedAt: now,
        });
      }

      await batch.commit();
      return { warrantiesAnonymised: warrantiesSnap.size };
    },
  };
}

export interface PrivacyDeps {
  readonly repo: PrivacyRepo;
  readonly audit: AuditWriter;
}

type AuthReq = { auth?: { uid: string; token: Record<string, unknown> } | null; data: unknown };

export async function handleExportMyData(req: AuthReq, deps: PrivacyDeps) {
  return runCallablePipeline(
    req,
    { name: 'exportMyData', schema: exportMyDataSchema, roles: ['customer'] },
    async ({ uid }) => {
      const bundle = await deps.repo.exportCustomerData(uid);
      await deps.audit.write({
        actorUid: uid,
        actorRole: 'customer',
        action: 'data_exported',
        subjectType: 'user',
        subjectId: uid,
        meta: { warrantyCount: bundle.warranties.length },
      });
      return { data: bundle };
    },
  );
}

export async function handleDeleteMyData(req: AuthReq, deps: PrivacyDeps) {
  return runCallablePipeline(
    req,
    { name: 'deleteMyData', schema: deleteMyDataSchema, roles: ['customer'] },
    async ({ uid }) => {
      const result = await deps.repo.deleteAndAnonymiseCustomer(uid);
      await deps.audit.write({
        actorUid: uid,
        actorRole: 'customer',
        action: 'data_deleted',
        subjectType: 'user',
        subjectId: uid,
        meta: { warrantiesAnonymised: result.warrantiesAnonymised },
      });
      return { ok: true, warrantiesAnonymised: result.warrantiesAnonymised };
    },
  );
}

export const exportMyData = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleExportMyData(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePrivacyRepo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const deleteMyData = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleDeleteMyData(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePrivacyRepo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
