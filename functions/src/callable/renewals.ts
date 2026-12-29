import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { z } from 'zod';

import { isRenewalEligible, renewedExpiry } from '../domain/eligibility.js';
import { firestoreDocIdSchema } from '../infra/query_guard.js';
import { SCALING_PROFILES } from '../infra/scaling.js';
import { runCallablePipeline } from '../middleware/pipeline.js';
import { createFirestoreAuditWriter, type AuditWriter } from '../services/audit.js';
import { getDb } from '../services/firebase.js';

export const listEligiblePlansSchema = z
  .object({
    warrantyId: firestoreDocIdSchema,
  })
  .strict();

export const purchaseRenewalSchema = z
  .object({
    requestId: z.string().trim().min(8).max(128).regex(/^[A-Za-z0-9._:-]+$/),
    warrantyId: firestoreDocIdSchema,
    planId: firestoreDocIdSchema,
    testPaymentToken: z.string().trim().min(4).max(128),
  })
  .strict();

export interface RenewalWarrantyDoc {
  readonly id: string;
  readonly customerUid: string | null;
  readonly manufacturerId?: string;
  readonly category: string;
  readonly expiresOn: string;
  readonly status: 'active' | 'expired' | 'void';
}

export interface RenewalPlanDoc {
  readonly id: string;
  readonly manufacturerId: string;
  readonly category: string;
  readonly name: string;
  readonly addMonths: number;
  readonly pricePaise: number;
  readonly windowDaysBeforeExpiry: number;
  readonly windowDaysAfterExpiry: number;
  readonly active: boolean;
}

export interface RenewalResult {
  readonly renewalId: string;
  readonly toExpiresOn: string;
  readonly receiptPath: string;
  readonly replayed?: boolean;
}

export interface RenewalRepo {
  getWarranty(warrantyId: string): Promise<RenewalWarrantyDoc | null>;
  listPlansForBrandCategory(manufacturerId: string, category: string): Promise<RenewalPlanDoc[]>;
  getPlan(planId: string): Promise<RenewalPlanDoc | null>;
  findRenewalByRequestId(requestId: string, customerUid: string): Promise<RenewalResult | null>;
  executeRenewalTxn(params: {
    requestId: string;
    warranty: RenewalWarrantyDoc;
    plan: RenewalPlanDoc;
    customerUid: string;
    toExpiresOn: string;
    receiptPath: string;
  }): Promise<{ renewalId: string }>;
}

export function createFirestoreRenewalRepo(): RenewalRepo {
  const db = getDb();

  return {
    async getWarranty(warrantyId) {
      const snap = await db.collection('warranties').doc(warrantyId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      const snapshot = (d['productSnapshot'] as Record<string, unknown> | undefined) ?? {};
      return {
        id: snap.id,
        customerUid: typeof d['customerUid'] === 'string' ? d['customerUid'] : null,
        ...(typeof d['manufacturerId'] === 'string' ? { manufacturerId: d['manufacturerId'] } : {}),
        category: String(snapshot['category'] ?? 'other'),
        expiresOn: String(d['expiresOn'] ?? ''),
        status: (d['status'] as RenewalWarrantyDoc['status']) ?? 'active',
      };
    },

    async listPlansForBrandCategory(manufacturerId, category) {
      const snap = await db
        .collection('plans')
        .where('manufacturerId', '==', manufacturerId)
        .where('category', '==', category)
        .where('active', '==', true)
        .get();
      return snap.docs.map((doc) => {
        const d = doc.data();
        return {
          id: doc.id,
          manufacturerId,
          category,
          name: String(d['name'] ?? ''),
          addMonths: Number(d['addMonths'] ?? 12),
          pricePaise: Number(d['pricePaise'] ?? 0),
          windowDaysBeforeExpiry: Number(d['windowDaysBeforeExpiry'] ?? 30),
          windowDaysAfterExpiry: Number(d['windowDaysAfterExpiry'] ?? 60),
          active: true,
        };
      });
    },

    async getPlan(planId) {
      const snap = await db.collection('plans').doc(planId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        id: snap.id,
        manufacturerId: String(d['manufacturerId'] ?? ''),
        category: String(d['category'] ?? ''),
        name: String(d['name'] ?? ''),
        addMonths: Number(d['addMonths'] ?? 12),
        pricePaise: Number(d['pricePaise'] ?? 0),
        windowDaysBeforeExpiry: Number(d['windowDaysBeforeExpiry'] ?? 30),
        windowDaysAfterExpiry: Number(d['windowDaysAfterExpiry'] ?? 60),
        active: d['active'] !== false,
      };
    },

    async findRenewalByRequestId(requestId, customerUid) {
      const snap = await db
        .collection('renewals')
        .where('requestId', '==', requestId)
        .where('customerUid', '==', customerUid)
        .limit(1)
        .get();
      const doc = snap.docs[0];
      if (!doc) return null;
      const d = doc.data();
      return {
        renewalId: doc.id,
        toExpiresOn: String(d['toExpiresOn'] ?? ''),
        receiptPath: String(d['receiptPath'] ?? ''),
      };
    },

    async executeRenewalTxn(params) {
      const renewalRef = db.collection('renewals').doc();
      const warrantyRef = db.collection('warranties').doc(params.warranty.id);
      const now = FieldValue.serverTimestamp();

      await db.runTransaction(async (tx) => {
        tx.set(renewalRef, {
          requestId: params.requestId,
          warrantyId: params.warranty.id,
          planId: params.plan.id,
          customerUid: params.customerUid,
          amountPaise: params.plan.pricePaise,
          paymentMode: 'test',
          status: 'paid',
          fromExpiresOn: params.warranty.expiresOn,
          toExpiresOn: params.toExpiresOn,
          receiptPath: params.receiptPath,
          createdAt: now,
        });

        tx.update(warrantyRef, {
          expiresOn: params.toExpiresOn,
          status: 'active',
          history: FieldValue.arrayUnion({
            type: 'renewed',
            at: new Date().toISOString(),
            byUid: params.customerUid,
            fromExpiresOn: params.warranty.expiresOn,
            toExpiresOn: params.toExpiresOn,
            planId: params.plan.id,
          }),
          updatedAt: now,
        });
      });

      return { renewalId: renewalRef.id };
    },
  };
}

export interface RenewalDeps {
  readonly repo: RenewalRepo;
  readonly audit: AuditWriter;
  readonly now?: () => Date;
}

type AuthReq = { auth?: { uid: string; token: Record<string, unknown> } | null; data: unknown };

export async function handleListEligiblePlans(req: AuthReq, deps: RenewalDeps) {
  const clock = deps.now ?? (() => new Date());

  return runCallablePipeline(
    req,
    { name: 'listEligiblePlans', schema: listEligiblePlansSchema, roles: ['customer'] },
    async ({ uid, input }) => {
      const warranty = await deps.repo.getWarranty(input.warrantyId);
      if (!warranty || warranty.customerUid !== uid) {
        throw new HttpsError('permission-denied', 'Warranty record not accessible.');
      }
      if (!warranty.manufacturerId) return { plans: [] };

      const now = clock();
      const allPlans = await deps.repo.listPlansForBrandCategory(
        warranty.manufacturerId,
        warranty.category,
      );
      const eligible = allPlans.filter((plan) =>
        isRenewalEligible(warranty.expiresOn, warranty.status, plan, now),
      );
      return { plans: eligible };
    },
  );
}

export async function handlePurchaseRenewal(req: AuthReq, deps: RenewalDeps): Promise<RenewalResult> {
  const clock = deps.now ?? (() => new Date());

  return runCallablePipeline(
    req,
    { name: 'purchaseRenewal', schema: purchaseRenewalSchema, roles: ['customer'] },
    async ({ uid, input }) => {
      // Idempotency check (FR-REN-05, IT-REN-03)
      const existing = await deps.repo.findRenewalByRequestId(input.requestId, uid);
      if (existing) {
        return { ...existing, replayed: true };
      }

      const warranty = await deps.repo.getWarranty(input.warrantyId);
      if (!warranty || warranty.customerUid !== uid) {
        throw new HttpsError('permission-denied', 'Warranty record not accessible.');
      }

      const plan = await deps.repo.getPlan(input.planId);
      if (!plan || !plan.active || plan.manufacturerId !== warranty.manufacturerId) {
        throw new HttpsError('failed-precondition', 'Plan is not valid for this warranty.', {
          errorCode: 'RENEWAL_NOT_ELIGIBLE',
        });
      }

      const now = clock();
      if (!isRenewalEligible(warranty.expiresOn, warranty.status, plan, now)) {
        throw new HttpsError('failed-precondition', 'Warranty is outside the renewal eligibility window.', {
          errorCode: 'RENEWAL_NOT_ELIGIBLE',
        });
      }

      const toExpiresOn = renewedExpiry(warranty.expiresOn, plan.addMonths, now);
      const receiptPath = `receipts/${uid}/${input.requestId}.pdf`;

      const { renewalId } = await deps.repo.executeRenewalTxn({
        requestId: input.requestId,
        warranty,
        plan,
        customerUid: uid,
        toExpiresOn,
        receiptPath,
      });

      await deps.audit.write({
        actorUid: uid,
        actorRole: 'customer',
        action: 'warranty_renewed',
        subjectType: 'renewal',
        subjectId: renewalId,
        meta: { warrantyId: warranty.id, planId: plan.id, paymentMode: 'test' },
      });

      return { renewalId, toExpiresOn, receiptPath };
    },
  );
}

export const listEligiblePlans = onCall(SCALING_PROFILES.publicRead, (request) =>
  handleListEligiblePlans(
    { auth: request.auth, data: request.data },
    { repo: createFirestoreRenewalRepo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const purchaseRenewal = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handlePurchaseRenewal(
    { auth: request.auth, data: request.data },
    { repo: createFirestoreRenewalRepo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
