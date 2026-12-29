import { createHash, randomBytes } from 'node:crypto';

import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { z } from 'zod';

import { GeminiRestClient, type ModelClient } from '../ai/client.js';
import { buildClaimClassifyPrompt, CLAIM_DRAFT_PROMPT_VERSION } from '../ai/prompts.js';
import { retrieveClauses, type PolicyClause } from '../ai/retriever.js';
import { isExpired } from '../domain/dates.js';
import { firestoreDocIdSchema } from '../infra/query_guard.js';
import type { BusinessStatus } from '../infra/rbac.js';
import { SCALING_PROFILES } from '../infra/scaling.js';
import { getOptionalSecret, serverSecrets } from '../infra/secrets.js';
import { runCallablePipeline } from '../middleware/pipeline.js';
import { createFirestoreAuditWriter, type AuditWriter } from '../services/audit.js';
import { getDb } from '../services/firebase.js';

export const CLAIM_CATEGORIES = [
  'manufacturing_defect',
  'accidental_damage',
  'installation_issue',
  'wear_and_tear',
  'out_of_scope',
] as const;

export const CLAIM_STATUSES = [
  'submitted',
  'in_review',
  'more_info_needed',
  'approved_by_manufacturer',
  'declined_by_manufacturer',
  'closed',
] as const;

export const startClaimDraftSchema = z
  .object({
    warrantyId: firestoreDocIdSchema,
    description: z.string().trim().min(10, 'Please describe the issue (min 10 chars)').max(1500),
    photoPaths: z.array(z.string().trim().min(1).max(300)).max(5).default([]),
  })
  .strict();

export const submitClaimSchema = z
  .object({
    draftId: firestoreDocIdSchema,
    confirmationToken: z.string().trim().min(16).max(128),
  })
  .strict();

export const updateClaimStatusSchema = z
  .object({
    claimId: firestoreDocIdSchema,
    status: z.enum([
      'in_review',
      'more_info_needed',
      'approved_by_manufacturer',
      'declined_by_manufacturer',
      'closed',
    ]),
    note: z.string().trim().max(500).optional(),
  })
  .strict();

const classifyOutputSchema = z.object({
  suggestedCategory: z.enum(CLAIM_CATEGORIES),
  confidence: z.number().min(0).max(1),
  summary: z.string().trim().min(1).max(600),
  matchedClauseIds: z.array(z.string().trim().min(1)).max(10),
  needsHumanReview: z.boolean(),
});

export interface ClaimDraftDoc {
  readonly id: string;
  readonly warrantyId: string;
  readonly customerUid: string;
  readonly manufacturerId: string;
  readonly description: string;
  readonly photoPaths: readonly string[];
  readonly suggestedCategory: (typeof CLAIM_CATEGORIES)[number];
  readonly confidence: number;
  readonly needsHumanReview: boolean;
  readonly explanationId: string;
  readonly tokenHash: string;
  readonly tokenExpiresAtMs: number;
  readonly usedAtMs: number | null;
}

export interface ClaimWarrantyDoc {
  readonly id: string;
  readonly customerUid: string | null;
  readonly manufacturerId?: string;
  readonly brand: string;
  readonly model: string;
  readonly purchaseOn: string;
  readonly expiresOn: string;
  readonly status: string;
  readonly policyId?: string;
}

export interface ClaimRepo {
  getBusinessStatus(kind: 'manufacturer', businessId: string): Promise<BusinessStatus | undefined>;
  getWarranty(warrantyId: string): Promise<ClaimWarrantyDoc | null>;
  getPolicy(policyId: string): Promise<{ id: string; clauses: PolicyClause[]; exclusions: string[] } | null>;
  saveExplanation(params: {
    subjectType: 'claim';
    subjectId: string;
    customerUid: string;
    manufacturerId: string;
    factsUsed: Array<{ key: string; value: string }>;
    clausesUsed: Array<{ policyId: string; clauseId: string; text: string }>;
    reasoningSteps: string[];
    advisory: true;
    promptVersion: string;
    modelName: string;
  }): Promise<string>;
  createDraft(draft: Omit<ClaimDraftDoc, 'id' | 'usedAtMs'>): Promise<string>;
  consumeDraftAndCreateClaim(params: {
    draftId: string;
    customerUid: string;
    tokenHash: string;
    nowMs: number;
  }): Promise<
    | { ok: true; claimId: string; manufacturerId: string }
    | { ok: false; reason: 'not_found' | 'forbidden' | 'invalid_token' | 'already_used' | 'expired' }
  >;
  getClaim(claimId: string): Promise<{ id: string; customerUid: string; manufacturerId: string; status: string } | null>;
  updateClaimStatus(params: {
    claimId: string;
    status: string;
    byUid: string;
    note?: string;
  }): Promise<void>;
  notify(params: { toUid: string; type: string; title: string; body: string; refKind: string; refId: string }): Promise<void>;
}

function hashToken(token: string): string {
  return createHash('sha256').update(token, 'utf8').digest('hex');
}

const TOKEN_TTL_MS = 10 * 60 * 1000; // 10 minutes (docs/06 section 7)

export function createFirestoreClaimRepo(): ClaimRepo {
  const db = getDb();

  return {
    async getBusinessStatus(_kind, businessId) {
      const snap = await db.collection('manufacturers').doc(businessId).get();
      if (!snap.exists) return undefined;
      return snap.data()?.['status'] as BusinessStatus | undefined;
    },

    async getWarranty(warrantyId) {
      const snap = await db.collection('warranties').doc(warrantyId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      const snapshot = (d['productSnapshot'] as Record<string, unknown> | undefined) ?? {};
      return {
        id: snap.id,
        customerUid: typeof d['customerUid'] === 'string' ? d['customerUid'] : null,
        ...(typeof d['manufacturerId'] === 'string' ? { manufacturerId: d['manufacturerId'] } : {}),
        brand: String(snapshot['brand'] ?? ''),
        model: String(snapshot['model'] ?? ''),
        purchaseOn: String(d['purchaseOn'] ?? ''),
        expiresOn: String(d['expiresOn'] ?? ''),
        status: String(d['status'] ?? 'active'),
        ...(typeof d['policyId'] === 'string' ? { policyId: d['policyId'] } : {}),
      };
    },

    async getPolicy(policyId) {
      const snap = await db.collection('policies').doc(policyId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        id: snap.id,
        clauses: Array.isArray(d['clauses']) ? (d['clauses'] as PolicyClause[]) : [],
        exclusions: Array.isArray(d['exclusions']) ? (d['exclusions'] as string[]) : [],
      };
    },

    async saveExplanation(params) {
      const ref = await db.collection('explanations').add({
        ...params,
        createdAt: FieldValue.serverTimestamp(),
      });
      return ref.id;
    },

    async createDraft(draft) {
      const ref = await db.collection('claimDrafts').add({
        ...draft,
        usedAtMs: null,
        createdAt: FieldValue.serverTimestamp(),
      });
      return ref.id;
    },

    async consumeDraftAndCreateClaim({ draftId, customerUid, tokenHash, nowMs }) {
      const draftRef = db.collection('claimDrafts').doc(draftId);
      const claimRef = db.collection('claims').doc();

      return db.runTransaction(async (tx) => {
        const snap = await tx.get(draftRef);
        if (!snap.exists) return { ok: false as const, reason: 'not_found' as const };

        const d = snap.data() as ClaimDraftDoc;
        if (d.customerUid !== customerUid) return { ok: false as const, reason: 'forbidden' as const };
        if (d.usedAtMs !== null) return { ok: false as const, reason: 'already_used' as const };
        if (nowMs > d.tokenExpiresAtMs) return { ok: false as const, reason: 'expired' as const };
        if (d.tokenHash !== tokenHash) return { ok: false as const, reason: 'invalid_token' as const };

        const now = FieldValue.serverTimestamp();
        tx.update(draftRef, { usedAtMs: nowMs });
        tx.set(claimRef, {
          warrantyId: d.warrantyId,
          customerUid: d.customerUid,
          manufacturerId: d.manufacturerId,
          description: d.description,
          photoPaths: d.photoPaths,
          status: 'submitted',
          statusHistory: [
            { status: 'submitted', at: new Date(nowMs).toISOString(), byUid: customerUid },
          ],
          aiCategory: d.suggestedCategory,
          aiConfidence: d.confidence,
          needsHumanReview: d.needsHumanReview,
          explanationId: d.explanationId,
          routedTo: d.manufacturerId,
          createdAt: now,
          updatedAt: now,
        });
        return { ok: true as const, claimId: claimRef.id, manufacturerId: d.manufacturerId };
      });
    },

    async getClaim(claimId) {
      const snap = await db.collection('claims').doc(claimId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        id: snap.id,
        customerUid: String(d['customerUid'] ?? ''),
        manufacturerId: String(d['manufacturerId'] ?? ''),
        status: String(d['status'] ?? 'submitted'),
      };
    },

    async updateClaimStatus({ claimId, status, byUid, note }) {
      const now = FieldValue.serverTimestamp();
      await db.collection('claims').doc(claimId).update({
        status,
        statusHistory: FieldValue.arrayUnion({
          status,
          at: new Date().toISOString(),
          byUid,
          ...(note ? { note } : {}),
        }),
        updatedAt: now,
      });
    },

    async notify(params) {
      await db.collection('notifications').add({
        toUid: params.toUid,
        type: params.type,
        title: params.title,
        body: params.body,
        ref: { kind: params.refKind, id: params.refId },
        readAt: null,
        channel: ['in_app'],
        createdAt: FieldValue.serverTimestamp(),
      });
    },
  };
}

export interface ClaimDeps {
  readonly repo: ClaimRepo;
  readonly audit: AuditWriter;
  readonly model: ModelClient | null;
  readonly now?: () => Date;
}

type AuthReq = { auth?: { uid: string; token: Record<string, unknown> } | null; data: unknown };

export async function handleStartClaimDraft(req: AuthReq, deps: ClaimDeps) {
  const clock = deps.now ?? (() => new Date());

  return runCallablePipeline(
    req,
    {
      name: 'startClaimDraft',
      schema: startClaimDraftSchema,
      roles: ['customer'],
      timeoutMs: 30_000,
    },
    async ({ uid, input }) => {
      const now = clock();
      const warranty = await deps.repo.getWarranty(input.warrantyId);
      if (!warranty || warranty.customerUid !== uid) {
        throw new HttpsError('permission-denied', 'Warranty record not accessible.');
      }

      const expired = warranty.expiresOn ? isExpired(warranty.expiresOn, now) : false;
      const expiryCheck = {
        passed: !expired && warranty.status !== 'void',
        expiresOn: warranty.expiresOn,
        status: warranty.status,
      };

      const policy = warranty.policyId ? await deps.repo.getPolicy(warranty.policyId) : null;
      const retrieved = policy
        ? retrieveClauses(policy.clauses, input.description, policy.exclusions, 4)
        : [];
      const retrievedIds = new Set(retrieved.map((c) => c.id));

      // AI classifies strictly as advisory — never rejects any claim (FR-CLM-03/04, IT-CLM-04).
      let suggestedCategory: (typeof CLAIM_CATEGORIES)[number] = 'out_of_scope';
      let confidence = 0.0;
      let summary = input.description.slice(0, 240);
      let matchedClauseIds = retrieved.map((c) => c.id);
      let needsHumanReview = true;
      let modelName = 'deterministic-fallback';

      if (deps.model) {
        const prompt = buildClaimClassifyPrompt(
          {
            brand: warranty.brand,
            model: warranty.model,
            purchaseOn: warranty.purchaseOn,
            expiresOn: warranty.expiresOn,
            status: warranty.status,
            verificationLevel: 'advisory',
          },
          retrieved,
          input.description,
        );
        try {
          const parsed = classifyOutputSchema.safeParse(JSON.parse(await deps.model.generateJson(prompt)));
          if (parsed.success && parsed.data.matchedClauseIds.every((id) => retrievedIds.has(id))) {
            suggestedCategory = parsed.data.suggestedCategory;
            confidence = parsed.data.confidence;
            summary = parsed.data.summary;
            matchedClauseIds = parsed.data.matchedClauseIds;
            needsHumanReview = parsed.data.needsHumanReview || !expiryCheck.passed;
            modelName = deps.model.modelName;
          }
        } catch {
          // Safe fallback keeps needsHumanReview = true so customer can still submit.
        }
      }

      if (!expiryCheck.passed) {
        needsHumanReview = true;
      }

      const explanationId = await deps.repo.saveExplanation({
        subjectType: 'claim',
        subjectId: warranty.id,
        customerUid: uid,
        manufacturerId: warranty.manufacturerId ?? '',
        factsUsed: [
          { key: 'expiryCheckPassed', value: String(expiryCheck.passed) },
          { key: 'expiresOn', value: warranty.expiresOn },
          { key: 'advisoryCategory', value: suggestedCategory },
        ],
        clausesUsed: retrieved
          .filter((c) => matchedClauseIds.includes(c.id))
          .map((c) => ({ policyId: policy?.id ?? '', clauseId: c.id, text: c.text })),
        reasoningSteps: [
          expiryCheck.passed
            ? 'Warranty is currently within the valid coverage date.'
            : 'Warranty appears expired or void; flagged for human review (never auto-rejected).',
          `Suggested advisory category: ${suggestedCategory} (manufacturer makes final decision).`,
        ],
        advisory: true,
        promptVersion: CLAIM_DRAFT_PROMPT_VERSION,
        modelName,
      });

      const confirmationToken = randomBytes(24).toString('base64url');
      const draftId = await deps.repo.createDraft({
        warrantyId: warranty.id,
        customerUid: uid,
        manufacturerId: warranty.manufacturerId ?? '',
        description: input.description,
        photoPaths: input.photoPaths,
        suggestedCategory,
        confidence,
        needsHumanReview,
        explanationId,
        tokenHash: hashToken(confirmationToken),
        tokenExpiresAtMs: now.getTime() + TOKEN_TTL_MS,
      });

      return {
        draftId,
        summary,
        expiryCheck,
        matchedClauses: retrieved.filter((c) => matchedClauseIds.includes(c.id)),
        suggestedCategory,
        needsHumanReview,
        explanationId,
        confirmationToken,
      };
    },
  );
}

export async function handleSubmitClaim(req: AuthReq, deps: Pick<ClaimDeps, 'repo' | 'audit' | 'now'>) {
  const clock = deps.now ?? (() => new Date());

  return runCallablePipeline(
    req,
    {
      name: 'submitClaim',
      schema: submitClaimSchema,
      roles: ['customer'],
    },
    async ({ uid, input }) => {
      const outcome = await deps.repo.consumeDraftAndCreateClaim({
        draftId: input.draftId,
        customerUid: uid,
        tokenHash: hashToken(input.confirmationToken),
        nowMs: clock().getTime(),
      });

      if (!outcome.ok) {
        if (outcome.reason === 'not_found') {
          throw new HttpsError('not-found', 'Claim draft not found.');
        }
        throw new HttpsError(
          'permission-denied',
          outcome.reason === 'already_used'
            ? 'Confirmation token has already been used.'
            : outcome.reason === 'expired'
              ? 'Confirmation token has expired. Please review the draft again.'
              : 'Invalid confirmation token.',
        );
      }

      await deps.audit.write({
        actorUid: uid,
        actorRole: 'customer',
        action: 'claim_submitted',
        subjectType: 'claim',
        subjectId: outcome.claimId,
        meta: { manufacturerId: outcome.manufacturerId },
      });

      return { claimId: outcome.claimId, status: 'submitted' };
    },
  );
}

export async function handleUpdateClaimStatus(req: AuthReq, deps: Pick<ClaimDeps, 'repo' | 'audit'>) {
  return runCallablePipeline(
    req,
    {
      name: 'updateClaimStatus',
      schema: updateClaimStatusSchema,
      roles: ['manufacturer'],
      permission: 'claim:update_status',
      loadBusinessStatus: (ctx) =>
        ctx.businessId
          ? deps.repo.getBusinessStatus('manufacturer', ctx.businessId)
          : Promise.resolve(undefined),
    },
    async ({ uid, authContext, input }) => {
      const manufacturerId = authContext?.businessId;
      const claim = await deps.repo.getClaim(input.claimId);
      if (!claim) throw new HttpsError('not-found', 'Claim not found.');
      if (claim.manufacturerId !== manufacturerId) {
        throw new HttpsError('permission-denied', 'Cannot update claim routed to another brand.');
      }

      await deps.repo.updateClaimStatus({
        claimId: input.claimId,
        status: input.status,
        byUid: uid,
        note: input.note,
      });

      await deps.repo.notify({
        toUid: claim.customerUid,
        type: 'claim_status_changed',
        title: 'Claim status updated',
        body: `Your warranty claim status is now ${input.status.replaceAll('_', ' ')}.`,
        refKind: 'claim',
        refId: input.claimId,
      });

      await deps.audit.write({
        actorUid: uid,
        actorRole: 'manufacturer',
        action: 'claim_status_updated',
        subjectType: 'claim',
        subjectId: input.claimId,
        meta: { previousStatus: claim.status, nextStatus: input.status },
      });

      return { ok: true };
    },
  );
}

function runtimeModel(): ModelClient | null {
  const apiKey = getOptionalSecret('GEMINI_API_KEY', serverSecrets.geminiApiKey);
  return apiKey ? new GeminiRestClient({ apiKey }) : null;
}

export const startClaimDraft = onCall(
  { ...SCALING_PROFILES.aiAssistant, secrets: [serverSecrets.geminiApiKey] },
  (request) =>
    handleStartClaimDraft(
      { auth: request.auth, data: request.data },
      { repo: createFirestoreClaimRepo(), audit: createFirestoreAuditWriter(getDb()), model: runtimeModel() },
    ),
);
export const submitClaim = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleSubmitClaim(
    { auth: request.auth, data: request.data },
    { repo: createFirestoreClaimRepo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const updateClaimStatus = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleUpdateClaimStatus(
    { auth: request.auth, data: request.data },
    { repo: createFirestoreClaimRepo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
