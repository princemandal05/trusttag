import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { z } from 'zod';

import { normaliseIndianMobile } from '../domain/phone.js';
import { firestoreDocIdSchema } from '../infra/query_guard.js';
import { SCALING_PROFILES } from '../infra/scaling.js';
import { runCallablePipeline } from '../middleware/pipeline.js';
import { createFirestoreAuditWriter, type AuditWriter } from '../services/audit.js';
import { getDb, getFirebaseAuth } from '../services/firebase.js';

export const registerBusinessSchema = z
  .object({
    kind: z.enum(['retailer', 'manufacturer']),
    name: z.string().trim().min(2, 'Business name is too short').max(120),
    city: z.string().trim().min(2).max(80).optional(),
    contact: z.string().trim().min(5, 'Contact details are required').max(120),
  })
  .strict();

export const adminDecideBusinessSchema = z
  .object({
    businessId: firestoreDocIdSchema,
    kind: z.enum(['retailer', 'manufacturer']),
    decision: z.enum(['verified', 'rejected', 'suspended']),
    note: z.string().trim().max(300).optional(),
  })
  .strict();

export const linkPendingWarrantiesSchema = z.object({}).strict();

export interface BusinessRecord {
  readonly id: string;
  readonly kind: 'retailer' | 'manufacturer';
  readonly ownerUid: string;
  readonly status: 'pending' | 'verified' | 'rejected' | 'suspended';
}

export interface Phase1AuthRepo {
  findBusinessByOwner(ownerUid: string): Promise<BusinessRecord | null>;
  createPendingBusiness(params: {
    kind: 'retailer' | 'manufacturer';
    ownerUid: string;
    name: string;
    city?: string;
    contact: string;
  }): Promise<string>;
  getBusinessById(
    kind: 'retailer' | 'manufacturer',
    businessId: string,
  ): Promise<BusinessRecord | null>;
  updateBusinessDecision(params: {
    kind: 'retailer' | 'manufacturer';
    businessId: string;
    ownerUid: string;
    decision: 'verified' | 'rejected' | 'suspended';
    note?: string;
  }): Promise<void>;
  setUserCustomClaims(uid: string, claims: Record<string, unknown>): Promise<void>;
  linkPendingByPhone(phoneE164: string, customerUid: string): Promise<number>;
}

export function createFirestorePhase1Repo(): Phase1AuthRepo {
  const db = getDb();
  const auth = getFirebaseAuth();

  return {
    async findBusinessByOwner(ownerUid) {
      for (const kind of ['retailer', 'manufacturer'] as const) {
        const col = kind === 'retailer' ? 'retailers' : 'manufacturers';
        const snap = await db.collection(col).where('ownerUid', '==', ownerUid).limit(1).get();
        const doc = snap.docs[0];
        if (doc) {
          const data = doc.data();
          return {
            id: doc.id,
            kind,
            ownerUid,
            status: (data['status'] as BusinessRecord['status']) ?? 'pending',
          };
        }
      }
      return null;
    },

    async createPendingBusiness({ kind, ownerUid, name, city, contact }) {
      const col = kind === 'retailer' ? 'retailers' : 'manufacturers';
      const ref = db.collection(col).doc();
      const now = FieldValue.serverTimestamp();

      const batch = db.batch();
      if (kind === 'retailer') {
        batch.set(ref, {
          shopName: name,
          ownerUid,
          city: city ?? '',
          contactPhone: contact,
          status: 'pending',
          createdAt: now,
          updatedAt: now,
        });
      } else {
        batch.set(ref, {
          brandName: name,
          ownerUid,
          contactEmail: contact,
          status: 'pending',
          categories: [],
          createdAt: now,
          updatedAt: now,
        });
      }

      batch.set(
        db.collection('users').doc(ownerUid),
        {
          role: kind,
          businessId: ref.id,
          status: 'pending',
          updatedAt: now,
        },
        { merge: true },
      );

      await batch.commit();
      return ref.id;
    },

    async getBusinessById(kind, businessId) {
      const col = kind === 'retailer' ? 'retailers' : 'manufacturers';
      const snap = await db.collection(col).doc(businessId).get();
      if (!snap.exists) return null;
      const data = snap.data() ?? {};
      return {
        id: snap.id,
        kind,
        ownerUid: String(data['ownerUid'] ?? ''),
        status: (data['status'] as BusinessRecord['status']) ?? 'pending',
      };
    },

    async updateBusinessDecision({ kind, businessId, ownerUid, decision, note }) {
      const col = kind === 'retailer' ? 'retailers' : 'manufacturers';
      const now = FieldValue.serverTimestamp();
      const batch = db.batch();

      batch.update(db.collection(col).doc(businessId), {
        status: decision,
        ...(note !== undefined ? { adminNote: note } : {}),
        decidedAt: now,
        updatedAt: now,
      });

      batch.set(
        db.collection('users').doc(ownerUid),
        {
          role: kind,
          businessId,
          status: decision,
          updatedAt: now,
        },
        { merge: true },
      );

      await batch.commit();
    },

    async setUserCustomClaims(uid, claims) {
      await auth.setCustomUserClaims(uid, claims);
    },

    async linkPendingByPhone(phoneE164, customerUid) {
      const linkRef = db.collection('pendingLinks').doc(phoneE164);
      return db.runTransaction(async (tx) => {
        const snap = await tx.get(linkRef);
        if (!snap.exists) return 0;

        const data = snap.data() ?? {};
        const warrantyIds = Array.isArray(data['warrantyIds'])
          ? (data['warrantyIds'] as unknown[]).filter(
              (id): id is string => typeof id === 'string' && id.length > 0,
            )
          : [];

        const now = FieldValue.serverTimestamp();
        for (const warrantyId of warrantyIds) {
          tx.update(db.collection('warranties').doc(warrantyId), {
            customerUid,
            updatedAt: now,
          });
        }
        tx.delete(linkRef);
        return warrantyIds.length;
      });
    },
  };
}

export async function handleRegisterBusiness(
  request: { auth?: { uid: string; token: Record<string, unknown> } | null; data: unknown },
  deps: { repo: Phase1AuthRepo; audit: AuditWriter },
): Promise<{ businessId: string; status: 'pending' }> {
  return runCallablePipeline(
    request,
    {
      name: 'registerBusiness',
      schema: registerBusinessSchema,
      roles: 'any_authenticated',
    },
    async ({ uid, input }) => {
      const existing = await deps.repo.findBusinessByOwner(uid);
      if (existing) {
        throw new HttpsError(
          'already-exists',
          'A business account is already registered for this user.',
        );
      }

      let normalisedContact = input.contact;
      if (input.kind === 'retailer') {
        const e164 = normaliseIndianMobile(input.contact);
        if (!e164) {
          throw new HttpsError(
            'invalid-argument',
            'contact: Enter a valid Indian mobile number.',
          );
        }
        normalisedContact = e164;
      } else if (!z.string().email().safeParse(input.contact).success) {
        throw new HttpsError('invalid-argument', 'contact: Enter a valid work email address.');
      }

      const businessId = await deps.repo.createPendingBusiness({
        kind: input.kind,
        ownerUid: uid,
        name: input.name,
        city: input.city,
        contact: normalisedContact,
      });

      await deps.audit.write({
        actorUid: uid,
        actorRole: 'unverified',
        action: 'business_registered',
        subjectType: input.kind,
        subjectId: businessId,
        meta: { status: 'pending' },
      });

      return { businessId, status: 'pending' };
    },
  );
}

export async function handleAdminDecideBusiness(
  request: { auth?: { uid: string; token: Record<string, unknown> } | null; data: unknown },
  deps: { repo: Phase1AuthRepo; audit: AuditWriter },
): Promise<{ ok: true }> {
  return runCallablePipeline(
    request,
    {
      name: 'adminDecideBusiness',
      schema: adminDecideBusinessSchema,
      roles: ['admin'],
      permission: 'business:verify',
    },
    async ({ uid, input }) => {
      const business = await deps.repo.getBusinessById(input.kind, input.businessId);
      if (!business || !business.ownerUid) {
        throw new HttpsError('not-found', 'Business record was not found.');
      }

      await deps.repo.updateBusinessDecision({
        kind: input.kind,
        businessId: input.businessId,
        ownerUid: business.ownerUid,
        decision: input.decision,
        note: input.note,
      });

      if (input.decision === 'verified') {
        await deps.repo.setUserCustomClaims(business.ownerUid, {
          role: input.kind,
          businessId: input.businessId,
        });
      } else {
        // Clear privileged business claim on reject/suspend.
        await deps.repo.setUserCustomClaims(business.ownerUid, {
          role: input.kind,
        });
      }

      await deps.audit.write({
        actorUid: uid,
        actorRole: 'admin',
        action: `business_${input.decision}`,
        subjectType: input.kind,
        subjectId: input.businessId,
        meta: { previousStatus: business.status, nextStatus: input.decision },
      });

      return { ok: true };
    },
  );
}

export async function handleLinkPendingWarranties(
  request: { auth?: { uid: string; token: Record<string, unknown> } | null; data: unknown },
  deps: { repo: Phase1AuthRepo; audit: AuditWriter },
): Promise<{ linkedCount: number }> {
  return runCallablePipeline(
    request,
    {
      name: 'linkPendingWarranties',
      schema: linkPendingWarrantiesSchema,
      roles: ['customer'],
    },
    async ({ uid, auth }) => {
      const rawPhone = auth.token['phone_number'];
      if (typeof rawPhone !== 'string' || rawPhone.length === 0) {
        return { linkedCount: 0 };
      }
      const e164 = normaliseIndianMobile(rawPhone);
      if (!e164) {
        return { linkedCount: 0 };
      }

      const linkedCount = await deps.repo.linkPendingByPhone(e164, uid);
      if (linkedCount > 0) {
        await deps.audit.write({
          actorUid: uid,
          actorRole: 'customer',
          action: 'pending_warranties_linked',
          subjectType: 'user',
          subjectId: uid,
          meta: { linkedCount },
        });
      }
      return { linkedCount };
    },
  );
}

/** Firebase Functions v2 export: register a new pending business account. */
export const registerBusiness = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleRegisterBusiness(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase1Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);

/** Firebase Functions v2 export: admin verifies, rejects, or suspends a business. */
export const adminDecideBusiness = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleAdminDecideBusiness(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase1Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);

/** Firebase Functions v2 export: links warranties issued to a customer's phone before sign-up. */
export const linkPendingWarranties = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleLinkPendingWarranties(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase1Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
