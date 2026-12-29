import { randomBytes, timingSafeEqual } from 'node:crypto';

import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { z } from 'zod';

import { addMonthsClamped, isFutureDate, InvalidDateError } from '../domain/dates.js';
import { normaliseIndianMobile } from '../domain/phone.js';
import { matchesSerialFormat, normaliseSerial, serialRegistryId } from '../domain/serial.js';
import { verificationLevel, type VerificationLevel } from '../domain/verification.js';
import { firestoreDocIdSchema } from '../infra/query_guard.js';
import {
  extractAuthContext,
  type BusinessStatus,
  type CallableAuthLike,
} from '../infra/rbac.js';
import { SCALING_PROFILES } from '../infra/scaling.js';
import { runCallablePipeline } from '../middleware/pipeline.js';
import { createFirestoreAuditWriter, type AuditWriter } from '../services/audit.js';
import { getDb } from '../services/firebase.js';

const ISO_DATE_SCHEMA = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Use YYYY-MM-DD date format');

export const issueWarrantySchema = z
  .object({
    customerPhone: z.string().trim().min(10).max(20),
    productId: firestoreDocIdSchema,
    serialNumber: z.string().trim().min(1).max(40),
    purchaseOn: ISO_DATE_SCHEMA,
    invoicePath: z.string().trim().min(1).max(300).optional(),
  })
  .strict();

export const addCustomerWarrantySchema = z
  .object({
    brand: z.string().trim().min(1).max(80),
    model: z.string().trim().min(1).max(100),
    serialNumber: z.string().trim().min(1).max(40),
    purchaseOn: ISO_DATE_SCHEMA,
    warrantyMonths: z.number().int().min(1).max(120),
    invoicePath: z.string().trim().min(1).max(300).optional(),
  })
  .strict();

export const verifyWarrantySchema = z
  .object({
    warrantyId: firestoreDocIdSchema,
    qrToken: z.string().trim().min(16).max(128),
  })
  .strict();

export const listAuthorisedProductsSchema = z
  .object({
    manufacturerId: firestoreDocIdSchema.optional(),
  })
  .strict();

export const getWarrantyTermsSchema = z
  .object({
    warrantyId: firestoreDocIdSchema,
  })
  .strict();

export interface WorkflowStepTrace {
  readonly name: string;
  readonly status: 'ok' | 'failed' | 'skipped';
  readonly detail: string;
  readonly at: string;
}

export interface ProductDoc {
  readonly id: string;
  readonly manufacturerId: string;
  readonly category: string;
  readonly brand: string;
  readonly model: string;
  readonly defaultWarrantyMonths: number;
  readonly serialFormat: string;
  readonly policyId?: string;
  readonly active: boolean;
}

export interface WarrantyDoc {
  readonly id: string;
  readonly manufacturerId?: string;
  readonly retailerId?: string;
  readonly customerUid: string | null;
  readonly brand: string;
  readonly model: string;
  readonly status: 'active' | 'expired' | 'void';
  readonly expiresOn: string;
  readonly verificationLevel: VerificationLevel;
  readonly qrToken?: string;
  readonly policyId?: string;
  readonly policyVersion?: number;
}

export interface PolicyDoc {
  readonly id: string;
  readonly title: string;
  readonly clauses: ReadonlyArray<{ readonly id: string; readonly heading: string; readonly text: string }>;
  readonly claimProcedure: string;
}

export interface AuthorisationCheckDoc {
  readonly manufacturerId: string;
  readonly categories: readonly string[];
  readonly status: 'invited' | 'requested' | 'approved' | 'rejected' | 'revoked';
}

export interface Phase3Repo {
  getBusinessStatus(kind: 'retailer' | 'manufacturer', businessId: string): Promise<BusinessStatus | undefined>;
  getProduct(productId: string): Promise<ProductDoc | null>;
  getApprovedAuthorisation(manufacturerId: string, retailerId: string): Promise<AuthorisationCheckDoc | null>;
  listApprovedAuthorisationsForRetailer(retailerId: string): Promise<AuthorisationCheckDoc[]>;
  listActiveProductsByManufacturer(manufacturerId: string): Promise<ProductDoc[]>;
  findCustomerUidByPhone(phoneE164: string): Promise<string | null>;
  createIssuedWarrantyTxn(params: {
    registryId: string;
    manufacturerId: string;
    retailerId: string;
    product: ProductDoc;
    serialNormalised: string;
    serialDisplay: string;
    customerPhone: string;
    customerUid: string | null;
    purchaseOn: string;
    expiresOn: string;
    level: VerificationLevel;
    qrToken: string;
    actorUid: string;
    invoicePath?: string;
    policyVersion?: number;
  }): Promise<{ ok: true; warrantyId: string } | { ok: false; reason: 'duplicate_serial' }>;
  createFlag(params: {
    kind: 'duplicate_serial_attempt';
    retailerId: string;
    detail: string;
  }): Promise<void>;
  createNotification(params: {
    toUid: string;
    type: string;
    title: string;
    body: string;
    refKind: string;
    refId: string;
  }): Promise<void>;
  saveWorkflowRun(params: {
    type: 'issuance';
    subjectId: string;
    actorUid: string;
    startedAtIso: string;
    finishedAtIso: string;
    outcome: 'success' | 'rejected' | 'error';
    steps: WorkflowStepTrace[];
    failureCode?: string;
  }): Promise<string>;
  createCustomerWarranty(params: {
    customerUid: string;
    brand: string;
    model: string;
    serialNormalised: string;
    serialDisplay: string;
    purchaseOn: string;
    warrantyMonths: number;
    expiresOn: string;
    invoicePath?: string;
  }): Promise<string>;
  getWarranty(warrantyId: string): Promise<WarrantyDoc | null>;
  getPolicy(policyId: string): Promise<PolicyDoc | null>;
}

function generateQrToken(): string {
  return randomBytes(24).toString('base64url');
}

function constantTimeEquals(a: string, b: string): boolean {
  const bufA = Buffer.from(a, 'utf8');
  const bufB = Buffer.from(b, 'utf8');
  if (bufA.length !== bufB.length) return false;
  return timingSafeEqual(bufA, bufB);
}

function isAuthorisedForCategory(
  authDoc: AuthorisationCheckDoc | null,
  category: string,
): boolean {
  if (!authDoc || authDoc.status !== 'approved') return false;
  // Empty categories list means authorised for all brand categories (docs/03).
  if (authDoc.categories.length === 0) return true;
  return authDoc.categories.includes(category);
}

function domainError(
  firebaseCode: 'failed-precondition' | 'already-exists' | 'not-found' | 'invalid-argument',
  errorCode: string,
  message: string,
): HttpsError {
  return new HttpsError(firebaseCode, message, { errorCode });
}

export function createFirestorePhase3Repo(): Phase3Repo {
  const db = getDb();

  return {
    async getBusinessStatus(kind, businessId) {
      const col = kind === 'retailer' ? 'retailers' : 'manufacturers';
      const snap = await db.collection(col).doc(businessId).get();
      if (!snap.exists) return undefined;
      return snap.data()?.['status'] as BusinessStatus | undefined;
    },

    async getProduct(productId) {
      const snap = await db.collection('products').doc(productId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        id: snap.id,
        manufacturerId: String(d['manufacturerId'] ?? ''),
        category: String(d['category'] ?? ''),
        brand: String(d['brand'] ?? ''),
        model: String(d['model'] ?? ''),
        defaultWarrantyMonths: Number(d['defaultWarrantyMonths'] ?? 12),
        serialFormat: String(d['serialFormat'] ?? ''),
        ...(typeof d['policyId'] === 'string' ? { policyId: d['policyId'] } : {}),
        active: d['active'] !== false,
      };
    },

    async getApprovedAuthorisation(manufacturerId, retailerId) {
      const snap = await db
        .collection('authorisations')
        .where('manufacturerId', '==', manufacturerId)
        .where('retailerId', '==', retailerId)
        .where('status', '==', 'approved')
        .limit(1)
        .get();
      const doc = snap.docs[0];
      if (!doc) return null;
      const d = doc.data();
      return {
        manufacturerId,
        categories: Array.isArray(d['categories']) ? (d['categories'] as string[]) : [],
        status: 'approved',
      };
    },

    async listApprovedAuthorisationsForRetailer(retailerId) {
      const snap = await db
        .collection('authorisations')
        .where('retailerId', '==', retailerId)
        .where('status', '==', 'approved')
        .get();
      return snap.docs.map((doc) => {
        const d = doc.data();
        return {
          manufacturerId: String(d['manufacturerId'] ?? ''),
          categories: Array.isArray(d['categories']) ? (d['categories'] as string[]) : [],
          status: 'approved' as const,
        };
      });
    },

    async listActiveProductsByManufacturer(manufacturerId) {
      const snap = await db
        .collection('products')
        .where('manufacturerId', '==', manufacturerId)
        .where('active', '==', true)
        .get();
      return snap.docs.map((doc) => {
        const d = doc.data();
        return {
          id: doc.id,
          manufacturerId,
          category: String(d['category'] ?? ''),
          brand: String(d['brand'] ?? ''),
          model: String(d['model'] ?? ''),
          defaultWarrantyMonths: Number(d['defaultWarrantyMonths'] ?? 12),
          serialFormat: String(d['serialFormat'] ?? ''),
          ...(typeof d['policyId'] === 'string' ? { policyId: d['policyId'] } : {}),
          active: true,
        };
      });
    },

    async findCustomerUidByPhone(phoneE164) {
      const snap = await db
        .collection('users')
        .where('phone', '==', phoneE164)
        .limit(1)
        .get();
      return snap.docs[0]?.id ?? null;
    },

    async createIssuedWarrantyTxn(params) {
      const registryRef = db.collection('serialRegistry').doc(params.registryId);
      const warrantyRef = db.collection('warranties').doc();
      const pendingRef = db.collection('pendingLinks').doc(params.customerPhone);

      return db.runTransaction(async (tx) => {
        const existingSerial = await tx.get(registryRef);
        if (existingSerial.exists) {
          return { ok: false as const, reason: 'duplicate_serial' as const };
        }

        const now = FieldValue.serverTimestamp();
        tx.create(registryRef, {
          warrantyId: warrantyRef.id,
          retailerId: params.retailerId,
          createdAt: now,
        });

        tx.set(warrantyRef, {
          manufacturerId: params.manufacturerId,
          retailerId: params.retailerId,
          productId: params.product.id,
          productSnapshot: {
            brand: params.product.brand,
            model: params.product.model,
            category: params.product.category,
          },
          serialNumber: params.serialNormalised,
          serialDisplay: params.serialDisplay,
          customerUid: params.customerUid,
          customerPhone: params.customerPhone,
          purchaseOn: params.purchaseOn,
          warrantyMonths: params.product.defaultWarrantyMonths,
          expiresOn: params.expiresOn,
          status: 'active',
          verificationLevel: params.level,
          ...(params.product.policyId ? { policyId: params.product.policyId } : {}),
          ...(params.policyVersion !== undefined ? { policyVersion: params.policyVersion } : {}),
          ...(params.invoicePath ? { invoicePath: params.invoicePath } : {}),
          qrToken: params.qrToken,
          source: 'retailer',
          history: [
            {
              type: 'issued',
              at: new Date().toISOString(),
              byUid: params.actorUid,
              fromExpiresOn: null,
              toExpiresOn: params.expiresOn,
            },
          ],
          createdAt: now,
          updatedAt: now,
        });

        if (!params.customerUid) {
          tx.set(
            pendingRef,
            {
              warrantyIds: FieldValue.arrayUnion(warrantyRef.id),
              updatedAt: now,
            },
            { merge: true },
          );
        }

        return { ok: true as const, warrantyId: warrantyRef.id };
      });
    },

    async createFlag(params) {
      await db.collection('flags').add({
        kind: params.kind,
        retailerId: params.retailerId,
        detail: params.detail,
        at: FieldValue.serverTimestamp(),
        resolvedAt: null,
      });
    },

    async createNotification(params) {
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

    async saveWorkflowRun(params) {
      const ref = await db.collection('workflowRuns').add(params);
      return ref.id;
    },

    async createCustomerWarranty(params) {
      const now = FieldValue.serverTimestamp();
      const ref = await db.collection('warranties').add({
        customerUid: params.customerUid,
        productSnapshot: {
          brand: params.brand,
          model: params.model,
          category: 'other',
        },
        serialNumber: params.serialNormalised,
        serialDisplay: params.serialDisplay,
        purchaseOn: params.purchaseOn,
        warrantyMonths: params.warrantyMonths,
        expiresOn: params.expiresOn,
        status: 'active',
        verificationLevel: 'customer_uploaded',
        ...(params.invoicePath ? { invoicePath: params.invoicePath } : {}),
        qrToken: generateQrToken(),
        source: 'customer_upload',
        history: [
          {
            type: 'issued',
            at: new Date().toISOString(),
            byUid: params.customerUid,
            fromExpiresOn: null,
            toExpiresOn: params.expiresOn,
          },
        ],
        createdAt: now,
        updatedAt: now,
      });
      return ref.id;
    },

    async getWarranty(warrantyId) {
      const snap = await db.collection('warranties').doc(warrantyId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      const snapshot = (d['productSnapshot'] as Record<string, unknown> | undefined) ?? {};
      return {
        id: snap.id,
        ...(typeof d['manufacturerId'] === 'string' ? { manufacturerId: d['manufacturerId'] } : {}),
        ...(typeof d['retailerId'] === 'string' ? { retailerId: d['retailerId'] } : {}),
        customerUid: typeof d['customerUid'] === 'string' ? d['customerUid'] : null,
        brand: String(snapshot['brand'] ?? ''),
        model: String(snapshot['model'] ?? ''),
        status: (d['status'] as WarrantyDoc['status']) ?? 'active',
        expiresOn: String(d['expiresOn'] ?? ''),
        verificationLevel: (d['verificationLevel'] as VerificationLevel) ?? 'customer_uploaded',
        ...(typeof d['qrToken'] === 'string' ? { qrToken: d['qrToken'] } : {}),
        ...(typeof d['policyId'] === 'string' ? { policyId: d['policyId'] } : {}),
        ...(typeof d['policyVersion'] === 'number' ? { policyVersion: d['policyVersion'] } : {}),
      };
    },

    async getPolicy(policyId) {
      const snap = await db.collection('policies').doc(policyId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        id: snap.id,
        title: String(d['title'] ?? ''),
        clauses: Array.isArray(d['clauses'])
          ? (d['clauses'] as PolicyDoc['clauses'])
          : [],
        claimProcedure: String(d['claimProcedure'] ?? ''),
      };
    },
  };
}

export interface Phase3Deps {
  readonly repo: Phase3Repo;
  readonly audit: AuditWriter;
  readonly now?: () => Date;
}

type AuthReq = { auth?: CallableAuthLike | null; data: unknown };

export async function handleIssueWarranty(req: AuthReq, deps: Phase3Deps) {
  const clock = deps.now ?? (() => new Date());

  return runCallablePipeline(
    req,
    {
      name: 'issueWarranty',
      schema: issueWarrantySchema,
      roles: ['retailer'],
      permission: 'warranty:issue',
      loadBusinessStatus: (ctx) =>
        ctx.businessId
          ? deps.repo.getBusinessStatus('retailer', ctx.businessId)
          : Promise.resolve(undefined),
    },
    async ({ uid, authContext, input }) => {
      const retailerId = authContext?.businessId;
      if (!retailerId) {
        throw new HttpsError('permission-denied', 'Missing business claim.');
      }

      const startedAt = clock();
      const steps: WorkflowStepTrace[] = [
        {
          name: 'authenticate_and_role',
          status: 'ok',
          detail: 'Verified retailer role and business status.',
          at: startedAt.toISOString(),
        },
      ];

      const recordFailure = async (stepName: string, detail: string, failureCode: string) => {
        steps.push({ name: stepName, status: 'failed', detail, at: clock().toISOString() });
        await deps.repo.saveWorkflowRun({
          type: 'issuance',
          subjectId: input.productId,
          actorUid: uid,
          startedAtIso: startedAt.toISOString(),
          finishedAtIso: clock().toISOString(),
          outcome: 'rejected',
          steps,
          failureCode,
        });
      };

      // Step 2: Validate phone, serial, purchase date
      const e164Phone = normaliseIndianMobile(input.customerPhone);
      if (!e164Phone) {
        await recordFailure('validate_input', 'Invalid Indian mobile number.', 'invalid-argument');
        throw domainError('invalid-argument', 'invalid-argument', 'Enter a valid Indian mobile number.');
      }
      const serial = normaliseSerial(input.serialNumber);
      try {
        if (isFutureDate(input.purchaseOn, startedAt)) {
          await recordFailure('validate_input', 'Purchase date is in the future.', 'PURCHASE_DATE_INVALID');
          throw domainError('invalid-argument', 'PURCHASE_DATE_INVALID', 'Purchase date cannot be in the future.');
        }
      } catch (err) {
        if (err instanceof InvalidDateError) {
          await recordFailure('validate_input', 'Invalid purchase date.', 'PURCHASE_DATE_INVALID');
          throw domainError('invalid-argument', 'PURCHASE_DATE_INVALID', 'Invalid purchase date.');
        }
        throw err;
      }
      steps.push({
        name: 'validate_input',
        status: 'ok',
        detail: 'Phone, serial, and purchase date validated.',
        at: clock().toISOString(),
      });

      // Step 3: Load active product
      const product = await deps.repo.getProduct(input.productId);
      if (!product || !product.active) {
        await recordFailure('load_product', 'Product missing or inactive.', 'PRODUCT_NOT_FOUND');
        throw domainError('not-found', 'PRODUCT_NOT_FOUND', 'Product was not found or is inactive.');
      }
      steps.push({
        name: 'load_product',
        status: 'ok',
        detail: `Loaded ${product.brand} ${product.model} (${product.category}).`,
        at: clock().toISOString(),
      });

      // Step 4: Check retailer authorisation for manufacturer + category
      const authDoc = await deps.repo.getApprovedAuthorisation(product.manufacturerId, retailerId);
      const authorised = isAuthorisedForCategory(authDoc, product.category);
      if (!authorised) {
        await recordFailure(
          'check_authorisation',
          'Retailer is not approved for this manufacturer/category.',
          'RETAILER_NOT_AUTHORISED',
        );
        throw domainError(
          'failed-precondition',
          'RETAILER_NOT_AUTHORISED',
          'You are not authorised to issue warranties for this brand or category.',
        );
      }
      steps.push({
        name: 'check_authorisation',
        status: 'ok',
        detail: `Authorised for ${product.category}.`,
        at: clock().toISOString(),
      });

      // Step 5: Check serial format
      if (!matchesSerialFormat(serial, product.serialFormat)) {
        await recordFailure('check_serial_format', 'Serial does not match format.', 'SERIAL_FORMAT_INVALID');
        throw domainError(
          'invalid-argument',
          'SERIAL_FORMAT_INVALID',
          'Serial number does not match the manufacturer format.',
        );
      }
      steps.push({
        name: 'check_serial_format',
        status: 'ok',
        detail: 'Serial matches manufacturer pattern.',
        at: clock().toISOString(),
      });

      // Step 6: Compute expiry & verification level, then run atomic serialRegistry transaction
      const mfrStatus = await deps.repo.getBusinessStatus('manufacturer', product.manufacturerId);
      const level = verificationLevel({
        source: 'retailer',
        manufacturerVerifiedOnPlatform: mfrStatus === 'verified',
        retailerAuthorised: authorised,
      });
      const expiresOn = addMonthsClamped(input.purchaseOn, product.defaultWarrantyMonths);
      const registryId = serialRegistryId(product.manufacturerId, serial);
      const customerUid = await deps.repo.findCustomerUidByPhone(e164Phone);
      const qrToken = generateQrToken();

      const txn = await deps.repo.createIssuedWarrantyTxn({
        registryId,
        manufacturerId: product.manufacturerId,
        retailerId,
        product,
        serialNormalised: serial,
        serialDisplay: serial,
        customerPhone: e164Phone,
        customerUid,
        purchaseOn: input.purchaseOn,
        expiresOn,
        level,
        qrToken,
        actorUid: uid,
        invoicePath: input.invoicePath,
      });

      if (!txn.ok) {
        await deps.repo.createFlag({
          kind: 'duplicate_serial_attempt',
          retailerId,
          detail: `Duplicate serial attempted for product ${product.id}.`,
        });
        await recordFailure(
          'check_serial_uniqueness',
          'Serial number already registered.',
          'SERIAL_ALREADY_REGISTERED',
        );
        throw domainError(
          'already-exists',
          'SERIAL_ALREADY_REGISTERED',
          'This serial number is already registered for the manufacturer.',
        );
      }

      steps.push({
        name: 'check_serial_uniqueness',
        status: 'ok',
        detail: customerUid
          ? `Warranty created and linked (level: ${level}).`
          : `Warranty created and queued for pending link (level: ${level}).`,
        at: clock().toISOString(),
      });

      // Step 7: Notify customer when account exists
      if (customerUid) {
        await deps.repo.createNotification({
          toUid: customerUid,
          type: 'warranty_issued',
          title: 'New digital warranty added',
          body: `${product.brand} ${product.model} is valid until ${expiresOn}.`,
          refKind: 'warranty',
          refId: txn.warrantyId,
        });
        steps.push({
          name: 'notify_customer',
          status: 'ok',
          detail: 'Customer notification created.',
          at: clock().toISOString(),
        });
      } else {
        steps.push({
          name: 'notify_customer',
          status: 'skipped',
          detail: 'Customer has not signed in yet; pending link saved.',
          at: clock().toISOString(),
        });
      }

      // Step 8: Audit log (IDs only)
      await deps.audit.write({
        actorUid: uid,
        actorRole: 'retailer',
        action: 'warranty_issued',
        subjectType: 'warranty',
        subjectId: txn.warrantyId,
        meta: {
          retailerId,
          manufacturerId: product.manufacturerId,
          productId: product.id,
          verificationLevel: level,
        },
      });

      // Step 9: Persist explainable workflow run trace
      const runId = await deps.repo.saveWorkflowRun({
        type: 'issuance',
        subjectId: txn.warrantyId,
        actorUid: uid,
        startedAtIso: startedAt.toISOString(),
        finishedAtIso: clock().toISOString(),
        outcome: 'success',
        steps,
      });

      return {
        warrantyId: txn.warrantyId,
        expiresOn,
        verificationLevel: level,
        runId,
      };
    },
  );
}

export async function handleAddCustomerWarranty(req: AuthReq, deps: Phase3Deps) {
  const clock = deps.now ?? (() => new Date());

  return runCallablePipeline(
    req,
    {
      name: 'addCustomerWarranty',
      schema: addCustomerWarrantySchema,
      roles: ['customer'],
    },
    async ({ uid, input }) => {
      const now = clock();
      try {
        if (isFutureDate(input.purchaseOn, now)) {
          throw domainError('invalid-argument', 'PURCHASE_DATE_INVALID', 'Purchase date cannot be in the future.');
        }
      } catch (err) {
        if (err instanceof InvalidDateError) {
          throw domainError('invalid-argument', 'PURCHASE_DATE_INVALID', 'Invalid purchase date.');
        }
        throw err;
      }

      const serial = normaliseSerial(input.serialNumber);
      const expiresOn = addMonthsClamped(input.purchaseOn, input.warrantyMonths);
      const warrantyId = await deps.repo.createCustomerWarranty({
        customerUid: uid,
        brand: input.brand,
        model: input.model,
        serialNormalised: serial,
        serialDisplay: serial,
        purchaseOn: input.purchaseOn,
        warrantyMonths: input.warrantyMonths,
        expiresOn,
        invoicePath: input.invoicePath,
      });

      await deps.audit.write({
        actorUid: uid,
        actorRole: 'customer',
        action: 'customer_warranty_added',
        subjectType: 'warranty',
        subjectId: warrantyId,
        meta: { verificationLevel: 'customer_uploaded' },
      });

      return { warrantyId };
    },
  );
}

/** Public QR verification endpoint — returns ONLY safe non-PII fields (SEC-07). */
export async function handleVerifyWarranty(
  data: unknown,
  deps: Pick<Phase3Deps, 'repo'>,
) {
  const parsed = verifyWarrantySchema.safeParse(data ?? {});
  if (!parsed.success) {
    throw new HttpsError('invalid-argument', 'Valid warrantyId and qrToken are required.');
  }

  const warranty = await deps.repo.getWarranty(parsed.data.warrantyId);
  if (!warranty || !warranty.qrToken) {
    throw new HttpsError('permission-denied', 'Verification token is invalid.');
  }

  if (!constantTimeEquals(parsed.data.qrToken, warranty.qrToken)) {
    throw new HttpsError('permission-denied', 'Verification token is invalid.');
  }

  return {
    brand: warranty.brand,
    model: warranty.model,
    status: warranty.status,
    expiresOn: warranty.expiresOn,
    verificationLevel: warranty.verificationLevel,
  };
}

export async function handleListAuthorisedProducts(req: AuthReq, deps: Phase3Deps) {
  return runCallablePipeline(
    req,
    {
      name: 'listAuthorisedProducts',
      schema: listAuthorisedProductsSchema,
      roles: ['retailer'],
      permission: 'warranty:read_issued',
      loadBusinessStatus: (ctx) =>
        ctx.businessId
          ? deps.repo.getBusinessStatus('retailer', ctx.businessId)
          : Promise.resolve(undefined),
    },
    async ({ authContext, input }) => {
      const retailerId = authContext?.businessId;
      if (!retailerId) throw new HttpsError('permission-denied', 'Missing business claim.');

      const auths = await deps.repo.listApprovedAuthorisationsForRetailer(retailerId);
      const filteredAuths = input.manufacturerId
        ? auths.filter((a) => a.manufacturerId === input.manufacturerId)
        : auths;

      const lists = await Promise.all(
        filteredAuths.map(async (authDoc) => {
          const products = await deps.repo.listActiveProductsByManufacturer(authDoc.manufacturerId);
          return products.filter((p) => isAuthorisedForCategory(authDoc, p.category));
        }),
      );

      return { products: lists.flat() };
    },
  );
}

export async function handleGetWarrantyTerms(req: AuthReq, deps: Phase3Deps) {
  return runCallablePipeline(
    req,
    {
      name: 'getWarrantyTerms',
      schema: getWarrantyTermsSchema,
      roles: ['customer', 'retailer', 'manufacturer', 'admin'],
    },
    async ({ auth, input }) => {
      const ctx = extractAuthContext(auth);
      const warranty = await deps.repo.getWarranty(input.warrantyId);
      if (!warranty) {
        throw new HttpsError('not-found', 'Warranty not found.');
      }

      const canRead =
        ctx.role === 'admin' ||
        warranty.customerUid === ctx.uid ||
        (ctx.role === 'retailer' && ctx.businessId !== undefined && ctx.businessId === warranty.retailerId) ||
        (ctx.role === 'manufacturer' && ctx.businessId !== undefined && ctx.businessId === warranty.manufacturerId);

      if (!canRead) {
        throw new HttpsError('permission-denied', 'You do not have access to these warranty terms.');
      }

      if (!warranty.policyId) {
        return { policyTitle: 'Standard Warranty', clauses: [], claimProcedure: '' };
      }

      const policy = await deps.repo.getPolicy(warranty.policyId);
      if (!policy) {
        throw new HttpsError('not-found', 'Policy document not found.');
      }

      return {
        policyTitle: policy.title,
        clauses: policy.clauses,
        claimProcedure: policy.claimProcedure,
      };
    },
  );
}

// Firebase Functions v2 exports
export const issueWarranty = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleIssueWarranty(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase3Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const addCustomerWarranty = onCall(SCALING_PROFILES.writeTransaction, (request) =>
  handleAddCustomerWarranty(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase3Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const verifyWarranty = onCall(SCALING_PROFILES.publicRead, (request) =>
  handleVerifyWarranty(request.data, { repo: createFirestorePhase3Repo() }),
);
export const listAuthorisedProducts = onCall(SCALING_PROFILES.publicRead, (request) =>
  handleListAuthorisedProducts(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase3Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
export const getWarrantyTerms = onCall(SCALING_PROFILES.publicRead, (request) =>
  handleGetWarrantyTerms(
    { auth: request.auth, data: request.data },
    { repo: createFirestorePhase3Repo(), audit: createFirestoreAuditWriter(getDb()) },
  ),
);
