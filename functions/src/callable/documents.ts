import { randomUUID } from 'node:crypto';

import { getStorage } from 'firebase-admin/storage';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { z } from 'zod';

import { firestoreDocIdSchema } from '../infra/query_guard.js';
import type { BusinessStatus } from '../infra/rbac.js';
import { SCALING_PROFILES } from '../infra/scaling.js';
import { runCallablePipeline } from '../middleware/pipeline.js';
import { createFirestoreAuditWriter, type AuditWriter } from '../services/audit.js';
import { getDb } from '../services/firebase.js';

export const MAX_UPLOAD_BYTES = 5 * 1024 * 1024; // 5 MB (matches storage.rules)
export const ALLOWED_UPLOAD_TYPES = ['image/jpeg', 'image/png', 'application/pdf'] as const;
export const SIGNED_URL_TTL_MS = 10 * 60 * 1000; // 10 minutes

const EXT_BY_MIME: Readonly<Record<(typeof ALLOWED_UPLOAD_TYPES)[number], string>> = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'application/pdf': 'pdf',
};

export const getUploadUrlSchema = z
  .object({
    purpose: z.enum(['invoice', 'claim_photo']),
    warrantyId: firestoreDocIdSchema.optional(),
    contentType: z.enum(ALLOWED_UPLOAD_TYPES),
    sizeBytes: z.number().int().min(1).max(MAX_UPLOAD_BYTES),
  })
  .strict();

export const getDocumentUrlSchema = z
  .object({
    kind: z.enum(['invoice', 'receipt']),
    warrantyId: firestoreDocIdSchema.optional(),
    renewalId: firestoreDocIdSchema.optional(),
  })
  .strict()
  .refine((v) => Boolean(v.warrantyId || v.renewalId), {
    message: 'Provide warrantyId or renewalId.',
  });

export interface DocumentRepo {
  getBusinessStatus(kind: 'retailer', businessId: string): Promise<BusinessStatus | undefined>;
  getWarrantyAccess(warrantyId: string): Promise<{
    customerUid: string | null;
    retailerId?: string;
    invoicePath?: string;
  } | null>;
  getRenewalAccess(renewalId: string): Promise<{
    customerUid: string;
    receiptPath?: string;
  } | null>;
  createSignedUploadUrl(path: string, contentType: string, expiresAtMs: number): Promise<string>;
  createSignedReadUrl(path: string, expiresAtMs: number): Promise<string>;
}

export function createFirestoreDocumentRepo(): DocumentRepo {
  const db = getDb();

  return {
    async getBusinessStatus(_kind, businessId) {
      const snap = await db.collection('retailers').doc(businessId).get();
      if (!snap.exists) return undefined;
      return snap.data()?.['status'] as BusinessStatus | undefined;
    },

    async getWarrantyAccess(warrantyId) {
      const snap = await db.collection('warranties').doc(warrantyId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        customerUid: typeof d['customerUid'] === 'string' ? d['customerUid'] : null,
        ...(typeof d['retailerId'] === 'string' ? { retailerId: d['retailerId'] } : {}),
        ...(typeof d['invoicePath'] === 'string' ? { invoicePath: d['invoicePath'] } : {}),
      };
    },

    async getRenewalAccess(renewalId) {
      const snap = await db.collection('renewals').doc(renewalId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        customerUid: String(d['customerUid'] ?? ''),
        ...(typeof d['receiptPath'] === 'string' ? { receiptPath: d['receiptPath'] } : {}),
      };
    },

    async createSignedUploadUrl(path, contentType, expiresAtMs) {
      try {
        const bucket = getStorage().bucket();
        const [url] = await bucket.file(path).getSignedUrl({
          version: 'v4',
          action: 'write',
          expires: expiresAtMs,
          contentType,
        });
        return url;
      } catch {
        throw new HttpsError(
          'failed-precondition',
          'Cloud Storage is not enabled on this project plan yet (requires Blaze).',
        );
      }
    },

    async createSignedReadUrl(path, expiresAtMs) {
      try {
        const bucket = getStorage().bucket();
        const [url] = await bucket.file(path).getSignedUrl({
          version: 'v4',
          action: 'read',
          expires: expiresAtMs,
        });
        return url;
      } catch {
        throw new HttpsError(
          'failed-precondition',
          'Cloud Storage is not enabled on this project plan yet (requires Blaze).',
        );
      }
    },
  };
}

export interface DocumentDeps {
  readonly repo: DocumentRepo;
  readonly audit: AuditWriter;
  readonly nowMs?: () => number;
}

type AuthReq = { auth?: { uid: string; token: Record<string, unknown> } | null; data: unknown };

export async function handleGetUploadUrl(req: AuthReq, deps: DocumentDeps) {
  const nowMs = deps.nowMs ?? (() => Date.now());

  return runCallablePipeline(
    req,
    {
      name: 'getUploadUrl',
      schema: getUploadUrlSchema,
      roles: ['retailer', 'customer'],
      loadBusinessStatus: (ctx) =>
        ctx.role === 'retailer' && ctx.businessId
          ? deps.repo.getBusinessStatus('retailer', ctx.businessId)
          : Promise.resolve(undefined),
    },
    async ({ uid, authContext, input }) => {
      const ext = EXT_BY_MIME[input.contentType];
      const fileName = `${randomUUID()}.${ext}`;
      const recordFolder = input.warrantyId ?? 'drafts';

      let path: string;
      if (input.purpose === 'invoice') {
        if (authContext?.role !== 'retailer' || !authContext.businessId || authContext.businessStatus !== 'verified') {
          throw new HttpsError('permission-denied', 'Only verified retailers can upload invoices.');
        }
        path = `invoices/${authContext.businessId}/${recordFolder}/${fileName}`;
      } else {
        if (authContext?.role !== 'customer') {
          throw new HttpsError('permission-denied', 'Only customers can upload claim photos.');
        }
        path = `claims/${uid}/${recordFolder}/${fileName}`;
      }

      const uploadUrl = await deps.repo.createSignedUploadUrl(
        path,
        input.contentType,
        nowMs() + SIGNED_URL_TTL_MS,
      );

      await deps.audit.write({
        actorUid: uid,
        actorRole: authContext.role,
        action: 'upload_url_issued',
        subjectType: input.purpose,
        subjectId: recordFolder,
        meta: { contentType: input.contentType, sizeBytes: input.sizeBytes },
      });

      return { uploadUrl, path };
    },
  );
}

export async function handleGetDocumentUrl(req: AuthReq, deps: DocumentDeps) {
  const nowMs = deps.nowMs ?? (() => Date.now());

  return runCallablePipeline(
    req,
    {
      name: 'getDocumentUrl',
      schema: getDocumentUrlSchema,
      roles: ['customer', 'retailer', 'admin'],
    },
    async ({ uid, authContext, input }) => {
      if (!authContext) throw new HttpsError('unauthenticated', 'Authentication required.');

      let targetPath: string | undefined;

      if (input.kind === 'invoice') {
        if (!input.warrantyId) {
          throw new HttpsError('invalid-argument', 'warrantyId is required for invoice URLs.');
        }
        const warranty = await deps.repo.getWarrantyAccess(input.warrantyId);
        if (!warranty || !warranty.invoicePath) {
          throw new HttpsError('not-found', 'Invoice not found.');
        }
        const allowed =
          authContext.role === 'admin' ||
          warranty.customerUid === uid ||
          (authContext.role === 'retailer' &&
            authContext.businessId !== undefined &&
            authContext.businessId === warranty.retailerId);
        if (!allowed) {
          throw new HttpsError('permission-denied', 'You do not have access to this invoice.');
        }
        targetPath = warranty.invoicePath;
      } else {
        if (!input.renewalId) {
          throw new HttpsError('invalid-argument', 'renewalId is required for receipt URLs.');
        }
        const renewal = await deps.repo.getRenewalAccess(input.renewalId);
        if (!renewal || !renewal.receiptPath) {
          throw new HttpsError('not-found', 'Receipt not found.');
        }
        const allowed = authContext.role === 'admin' || renewal.customerUid === uid;
        if (!allowed) {
          throw new HttpsError('permission-denied', 'You do not have access to this receipt.');
        }
        targetPath = renewal.receiptPath;
      }

      const url = await deps.repo.createSignedReadUrl(targetPath, nowMs() + SIGNED_URL_TTL_MS);
      return { url };
    },
  );
}

export const getUploadUrl = onCall(SCALING_PROFILES.publicRead, (request) =>
  handleGetUploadUrl(
    { auth: request.auth, data: request.data },
    { repo: createFirestoreDocumentRepo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const getDocumentUrl = onCall(SCALING_PROFILES.publicRead, (request) =>
  handleGetDocumentUrl(
    { auth: request.auth, data: request.data },
    { repo: createFirestoreDocumentRepo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
