import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { z } from 'zod';

import { normaliseIndianMobile } from '../domain/phone.js';
import { firestoreDocIdSchema } from '../infra/query_guard.js';
import type { BusinessStatus } from '../infra/rbac.js';
import { SCALING_PROFILES } from '../infra/scaling.js';
import { runCallablePipeline } from '../middleware/pipeline.js';
import { createFirestoreAuditWriter, type AuditWriter } from '../services/audit.js';
import { getDb } from '../services/firebase.js';

const categoryListSchema = z.array(z.string().trim().min(2).max(40)).max(20).default([]);

export const inviteRetailerSchema = z
  .object({
    retailerContact: z.string().trim().min(5).max(120),
    categories: categoryListSchema,
  })
  .strict();

export const requestAuthorisationSchema = z
  .object({
    manufacturerId: firestoreDocIdSchema,
    categories: categoryListSchema,
  })
  .strict();

export const decideAuthorisationSchema = z
  .object({
    authId: firestoreDocIdSchema,
    decision: z.enum(['approved', 'rejected', 'revoked']),
  })
  .strict();

export const upsertProductSchema = z
  .object({
    productId: firestoreDocIdSchema.optional(),
    category: z.string().trim().min(2).max(40),
    brand: z.string().trim().min(1).max(80),
    model: z.string().trim().min(1).max(100),
    defaultWarrantyMonths: z.number().int().min(1).max(120),
    serialFormat: z.string().trim().min(1).max(100),
    policyId: firestoreDocIdSchema.optional(),
    active: z.boolean().default(true),
  })
  .strict();

export const policyClauseSchema = z
  .object({
    id: z.string().trim().min(1).max(20),
    heading: z.string().trim().min(2).max(100),
    text: z.string().trim().min(5).max(2000),
  })
  .strict();

export const upsertPolicySchema = z
  .object({
    policyId: firestoreDocIdSchema.optional(),
    category: z.string().trim().min(2).max(40),
    title: z.string().trim().min(3).max(140),
    clauses: z.array(policyClauseSchema).min(1).max(60),
    exclusions: z.array(z.string().trim().min(1).max(20)).max(40).default([]),
    claimProcedure: z.string().trim().min(5).max(2000),
  })
  .strict();

export const upsertPlanSchema = z
  .object({
    planId: firestoreDocIdSchema.optional(),
    category: z.string().trim().min(2).max(40),
    name: z.string().trim().min(2).max(100),
    addMonths: z.number().int().min(1).max(60),
    pricePaise: z.number().int().min(0).max(50_000_000),
    windowDaysBeforeExpiry: z.number().int().min(0).max(365),
    windowDaysAfterExpiry: z.number().int().min(0).max(365),
    active: z.boolean().default(true),
  })
  .strict();

export interface BusinessSummary {
  readonly id: string;
  readonly name: string;
  readonly ownerUid: string;
  readonly status: BusinessStatus;
}

export interface AuthorisationRecord {
  readonly id: string;
  readonly manufacturerId: string;
  readonly retailerId: string;
  readonly manufacturerOwnerUid: string;
  readonly retailerOwnerUid: string;
  readonly status: 'invited' | 'requested' | 'approved' | 'rejected' | 'revoked';
}

export interface Phase2Repo {
  getBusinessStatus(kind: 'retailer' | 'manufacturer', businessId: string): Promise<BusinessStatus | undefined>;
  getManufacturer(manufacturerId: string): Promise<BusinessSummary | null>;
  getRetailer(retailerId: string): Promise<BusinessSummary | null>;
  findRetailerByContact(contact: string): Promise<BusinessSummary | null>;
  findActiveAuthorisation(manufacturerId: string, retailerId: string): Promise<AuthorisationRecord | null>;
  createAuthorisation(params: {
    manufacturerId: string;
    retailerId: string;
    manufacturerName: string;
    retailerName: string;
    manufacturerOwnerUid: string;
    retailerOwnerUid: string;
    status: 'invited' | 'requested';
    categories: string[];
    initiatedBy: 'manufacturer' | 'retailer';
  }): Promise<string>;
  getAuthorisation(authId: string): Promise<AuthorisationRecord | null>;
  updateAuthorisationDecision(authId: string, decision: 'approved' | 'rejected' | 'revoked'): Promise<void>;
  upsertProduct(manufacturerId: string, data: z.infer<typeof upsertProductSchema>): Promise<string>;
  getProductOwner(productId: string): Promise<string | null>;
  upsertPolicy(
    manufacturerId: string,
    data: z.infer<typeof upsertPolicySchema>,
  ): Promise<{ policyId: string; version: number }>;
  upsertPlan(manufacturerId: string, data: z.infer<typeof upsertPlanSchema>): Promise<string>;
  getPlanOwner(planId: string): Promise<string | null>;
}

function isValidRegex(pattern: string): boolean {
  try {
    new RegExp(pattern);
    return true;
  } catch {
    return false;
  }
}

export function createFirestorePhase2Repo(): Phase2Repo {
  const db = getDb();

  return {
    async getBusinessStatus(kind, businessId) {
      const col = kind === 'retailer' ? 'retailers' : 'manufacturers';
      const snap = await db.collection(col).doc(businessId).get();
      if (!snap.exists) return undefined;
      return snap.data()?.['status'] as BusinessStatus | undefined;
    },

    async getManufacturer(manufacturerId) {
      const snap = await db.collection('manufacturers').doc(manufacturerId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        id: snap.id,
        name: String(d['brandName'] ?? ''),
        ownerUid: String(d['ownerUid'] ?? ''),
        status: (d['status'] as BusinessStatus) ?? 'pending',
      };
    },

    async getRetailer(retailerId) {
      const snap = await db.collection('retailers').doc(retailerId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        id: snap.id,
        name: String(d['shopName'] ?? ''),
        ownerUid: String(d['ownerUid'] ?? ''),
        status: (d['status'] as BusinessStatus) ?? 'pending',
      };
    },

    async findRetailerByContact(contact) {
      const e164 = normaliseIndianMobile(contact);
      const snap = e164
        ? await db.collection('retailers').where('contactPhone', '==', e164).limit(1).get()
        : await db.collection('retailers').where('contactEmail', '==', contact.toLowerCase()).limit(1).get();
      const doc = snap.docs[0];
      if (!doc) return null;
      const d = doc.data();
      return {
        id: doc.id,
        name: String(d['shopName'] ?? ''),
        ownerUid: String(d['ownerUid'] ?? ''),
        status: (d['status'] as BusinessStatus) ?? 'pending',
      };
    },

    async findActiveAuthorisation(manufacturerId, retailerId) {
      const snap = await db
        .collection('authorisations')
        .where('manufacturerId', '==', manufacturerId)
        .where('retailerId', '==', retailerId)
        .get();
      for (const doc of snap.docs) {
        const d = doc.data();
        const status = d['status'] as AuthorisationRecord['status'];
        if (status !== 'revoked' && status !== 'rejected') {
          return {
            id: doc.id,
            manufacturerId,
            retailerId,
            manufacturerOwnerUid: String(d['manufacturerOwnerUid'] ?? ''),
            retailerOwnerUid: String(d['retailerOwnerUid'] ?? ''),
            status,
          };
        }
      }
      return null;
    },

    async createAuthorisation(params) {
      const now = FieldValue.serverTimestamp();
      const ref = await db.collection('authorisations').add({
        ...params,
        createdAt: now,
        updatedAt: now,
      });
      return ref.id;
    },

    async getAuthorisation(authId) {
      const snap = await db.collection('authorisations').doc(authId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        id: snap.id,
        manufacturerId: String(d['manufacturerId'] ?? ''),
        retailerId: String(d['retailerId'] ?? ''),
        manufacturerOwnerUid: String(d['manufacturerOwnerUid'] ?? ''),
        retailerOwnerUid: String(d['retailerOwnerUid'] ?? ''),
        status: (d['status'] as AuthorisationRecord['status']) ?? 'requested',
      };
    },

    async updateAuthorisationDecision(authId, decision) {
      const now = FieldValue.serverTimestamp();
      await db.collection('authorisations').doc(authId).update({
        status: decision,
        decidedAt: now,
        updatedAt: now,
      });
    },

    async getProductOwner(productId) {
      const snap = await db.collection('products').doc(productId).get();
      if (!snap.exists) return null;
      return String(snap.data()?.['manufacturerId'] ?? '');
    },

    async upsertProduct(manufacturerId, data) {
      const now = FieldValue.serverTimestamp();
      const ref = data.productId
        ? db.collection('products').doc(data.productId)
        : db.collection('products').doc();
      const { productId: _unused, ...fields } = data;
      void _unused;
      await ref.set(
        {
          ...fields,
          manufacturerId,
          updatedAt: now,
          ...(data.productId ? {} : { createdAt: now }),
        },
        { merge: Boolean(data.productId) },
      );
      return ref.id;
    },

    async upsertPolicy(manufacturerId, data) {
      const now = FieldValue.serverTimestamp();
      const ref = data.policyId
        ? db.collection('policies').doc(data.policyId)
        : db.collection('policies').doc();

      return db.runTransaction(async (tx) => {
        let version = 1;
        if (data.policyId) {
          const existing = await tx.get(ref);
          if (existing.exists) {
            const owner = String(existing.data()?.['manufacturerId'] ?? '');
            if (owner && owner !== manufacturerId) {
              throw new HttpsError('permission-denied', 'Cannot modify another brand policy.');
            }
            const currentVer = Number(existing.data()?.['version'] ?? 1);
            version = Number.isFinite(currentVer) ? currentVer + 1 : 2;
          }
        }
        tx.set(ref, {
          manufacturerId,
          category: data.category,
          title: data.title,
          clauses: data.clauses,
          exclusions: data.exclusions,
          claimProcedure: data.claimProcedure,
          version,
          active: true,
          updatedAt: now,
          ...(version === 1 ? { createdAt: now } : {}),
        });
        return { policyId: ref.id, version };
      });
    },

    async getPlanOwner(planId) {
      const snap = await db.collection('plans').doc(planId).get();
      if (!snap.exists) return null;
      return String(snap.data()?.['manufacturerId'] ?? '');
    },

    async upsertPlan(manufacturerId, data) {
      const now = FieldValue.serverTimestamp();
      const ref = data.planId
        ? db.collection('plans').doc(data.planId)
        : db.collection('plans').doc();
      const { planId: _unused, ...fields } = data;
      void _unused;
      await ref.set(
        {
          ...fields,
          manufacturerId,
          updatedAt: now,
          ...(data.planId ? {} : { createdAt: now }),
        },
        { merge: Boolean(data.planId) },
      );
      return ref.id;
    },
  };
}

export interface Phase2Deps {
  readonly repo: Phase2Repo;
  readonly audit: AuditWriter;
}

type AuthReq = { auth?: { uid: string; token: Record<string, unknown> } | null; data: unknown };

export async function handleInviteRetailer(req: AuthReq, deps: Phase2Deps) {
  return runCallablePipeline(
    req,
    {
      name: 'inviteRetailer',
      schema: inviteRetailerSchema,
      roles: ['manufacturer'],
      permission: 'authorisation:decide',
      loadBusinessStatus: (ctx) =>
        ctx.businessId ? deps.repo.getBusinessStatus('manufacturer', ctx.businessId) : Promise.resolve(undefined),
    },
    async ({ uid, authContext, input }) => {
      const manufacturerId = authContext?.businessId;
      if (!manufacturerId) throw new HttpsError('permission-denied', 'Missing business claim.');

      const mfr = await deps.repo.getManufacturer(manufacturerId);
      if (!mfr) throw new HttpsError('not-found', 'Manufacturer profile not found.');

      const retailer = await deps.repo.findRetailerByContact(input.retailerContact);
      if (!retailer) throw new HttpsError('not-found', 'No registered retailer matches that contact.');

      const existing = await deps.repo.findActiveAuthorisation(manufacturerId, retailer.id);
      if (existing) {
        throw new HttpsError('already-exists', 'An active authorisation already exists for this retailer.');
      }

      const authId = await deps.repo.createAuthorisation({
        manufacturerId,
        retailerId: retailer.id,
        manufacturerName: mfr.name,
        retailerName: retailer.name,
        manufacturerOwnerUid: mfr.ownerUid,
        retailerOwnerUid: retailer.ownerUid,
        status: 'invited',
        categories: input.categories,
        initiatedBy: 'manufacturer',
      });

      await deps.audit.write({
        actorUid: uid,
        actorRole: 'manufacturer',
        action: 'authorisation_invited',
        subjectType: 'authorisation',
        subjectId: authId,
        meta: { manufacturerId, retailerId: retailer.id },
      });
      return { authId };
    },
  );
}

export async function handleRequestAuthorisation(req: AuthReq, deps: Phase2Deps) {
  return runCallablePipeline(
    req,
    {
      name: 'requestAuthorisation',
      schema: requestAuthorisationSchema,
      roles: ['retailer'],
      permission: 'authorisation:request',
      loadBusinessStatus: (ctx) =>
        ctx.businessId ? deps.repo.getBusinessStatus('retailer', ctx.businessId) : Promise.resolve(undefined),
    },
    async ({ uid, authContext, input }) => {
      const retailerId = authContext?.businessId;
      if (!retailerId) throw new HttpsError('permission-denied', 'Missing business claim.');

      const retailer = await deps.repo.getRetailer(retailerId);
      if (!retailer) throw new HttpsError('not-found', 'Retailer profile not found.');

      const mfr = await deps.repo.getManufacturer(input.manufacturerId);
      if (!mfr || mfr.status !== 'verified') {
        throw new HttpsError('not-found', 'Verified manufacturer not found.');
      }

      const existing = await deps.repo.findActiveAuthorisation(mfr.id, retailerId);
      if (existing) {
        throw new HttpsError('already-exists', 'Authorisation request already exists.');
      }

      const authId = await deps.repo.createAuthorisation({
        manufacturerId: mfr.id,
        retailerId,
        manufacturerName: mfr.name,
        retailerName: retailer.name,
        manufacturerOwnerUid: mfr.ownerUid,
        retailerOwnerUid: retailer.ownerUid,
        status: 'requested',
        categories: input.categories,
        initiatedBy: 'retailer',
      });

      await deps.audit.write({
        actorUid: uid,
        actorRole: 'retailer',
        action: 'authorisation_requested',
        subjectType: 'authorisation',
        subjectId: authId,
        meta: { manufacturerId: mfr.id, retailerId },
      });
      return { authId };
    },
  );
}

export async function handleDecideAuthorisation(req: AuthReq, deps: Phase2Deps) {
  return runCallablePipeline(
    req,
    {
      name: 'decideAuthorisation',
      schema: decideAuthorisationSchema,
      roles: ['manufacturer'],
      permission: 'authorisation:decide',
      loadBusinessStatus: (ctx) =>
        ctx.businessId ? deps.repo.getBusinessStatus('manufacturer', ctx.businessId) : Promise.resolve(undefined),
    },
    async ({ uid, authContext, input }) => {
      const manufacturerId = authContext?.businessId;
      const record = await deps.repo.getAuthorisation(input.authId);
      if (!record) throw new HttpsError('not-found', 'Authorisation record not found.');

      if (record.manufacturerId !== manufacturerId || record.manufacturerOwnerUid !== uid) {
        throw new HttpsError('permission-denied', 'Cannot decide authorisation for another brand.');
      }

      await deps.repo.updateAuthorisationDecision(input.authId, input.decision);
      await deps.audit.write({
        actorUid: uid,
        actorRole: 'manufacturer',
        action: `authorisation_${input.decision}`,
        subjectType: 'authorisation',
        subjectId: input.authId,
        meta: { manufacturerId, retailerId: record.retailerId, previousStatus: record.status },
      });
      return { ok: true };
    },
  );
}

export async function handleUpsertProduct(req: AuthReq, deps: Phase2Deps) {
  return runCallablePipeline(
    req,
    {
      name: 'upsertProduct',
      schema: upsertProductSchema,
      roles: ['manufacturer'],
      permission: 'catalogue:manage',
      loadBusinessStatus: (ctx) =>
        ctx.businessId ? deps.repo.getBusinessStatus('manufacturer', ctx.businessId) : Promise.resolve(undefined),
    },
    async ({ uid, authContext, input }) => {
      const manufacturerId = authContext?.businessId;
      if (!manufacturerId) throw new HttpsError('permission-denied', 'Missing business claim.');

      if (!isValidRegex(input.serialFormat)) {
        throw new HttpsError('invalid-argument', 'serialFormat: Invalid regular expression.');
      }

      if (input.productId) {
        const owner = await deps.repo.getProductOwner(input.productId);
        if (owner && owner !== manufacturerId) {
          throw new HttpsError('permission-denied', 'Cannot modify another brand product.');
        }
      }

      const productId = await deps.repo.upsertProduct(manufacturerId, input);
      await deps.audit.write({
        actorUid: uid,
        actorRole: 'manufacturer',
        action: input.productId ? 'product_updated' : 'product_created',
        subjectType: 'product',
        subjectId: productId,
        meta: { manufacturerId, category: input.category },
      });
      return { productId };
    },
  );
}

export async function handleUpsertPolicy(req: AuthReq, deps: Phase2Deps) {
  return runCallablePipeline(
    req,
    {
      name: 'upsertPolicy',
      schema: upsertPolicySchema,
      roles: ['manufacturer'],
      permission: 'catalogue:manage',
      loadBusinessStatus: (ctx) =>
        ctx.businessId ? deps.repo.getBusinessStatus('manufacturer', ctx.businessId) : Promise.resolve(undefined),
    },
    async ({ uid, authContext, input }) => {
      const manufacturerId = authContext?.businessId;
      if (!manufacturerId) throw new HttpsError('permission-denied', 'Missing business claim.');

      const result = await deps.repo.upsertPolicy(manufacturerId, input);
      await deps.audit.write({
        actorUid: uid,
        actorRole: 'manufacturer',
        action: 'policy_published',
        subjectType: 'policy',
        subjectId: result.policyId,
        meta: { manufacturerId, version: result.version, clauseCount: input.clauses.length },
      });
      return result;
    },
  );
}

export async function handleUpsertPlan(req: AuthReq, deps: Phase2Deps) {
  return runCallablePipeline(
    req,
    {
      name: 'upsertPlan',
      schema: upsertPlanSchema,
      roles: ['manufacturer'],
      permission: 'catalogue:manage',
      loadBusinessStatus: (ctx) =>
        ctx.businessId ? deps.repo.getBusinessStatus('manufacturer', ctx.businessId) : Promise.resolve(undefined),
    },
    async ({ uid, authContext, input }) => {
      const manufacturerId = authContext?.businessId;
      if (!manufacturerId) throw new HttpsError('permission-denied', 'Missing business claim.');

      if (input.planId) {
        const owner = await deps.repo.getPlanOwner(input.planId);
        if (owner && owner !== manufacturerId) {
          throw new HttpsError('permission-denied', 'Cannot modify another brand plan.');
        }
      }

      const planId = await deps.repo.upsertPlan(manufacturerId, input);
      await deps.audit.write({
        actorUid: uid,
        actorRole: 'manufacturer',
        action: input.planId ? 'plan_updated' : 'plan_created',
        subjectType: 'plan',
        subjectId: planId,
        meta: { manufacturerId, addMonths: input.addMonths },
      });
      return { planId };
    },
  );
}

// Firebase Functions v2 exports
export const inviteRetailer = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleInviteRetailer(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase2Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const requestAuthorisation = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleRequestAuthorisation(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase2Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const decideAuthorisation = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleDecideAuthorisation(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase2Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const upsertProduct = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleUpsertProduct(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase2Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const upsertPolicy = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleUpsertPolicy(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase2Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const upsertPlan = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleUpsertPlan(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase2Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
