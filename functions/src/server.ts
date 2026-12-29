import { createServer, type IncomingMessage, type ServerResponse } from 'node:http';

import { HttpsError } from 'firebase-functions/v2/https';

import {
  createFirestorePhase1Repo,
  handleAdminDecideBusiness,
  handleLinkPendingWarranties,
  handleRegisterBusiness,
} from './callable/auth.js';
import {
  createFirestorePhase2Repo,
  handleDecideAuthorisation,
  handleInviteRetailer,
  handleRequestAuthorisation,
  handleUpsertPlan,
  handleUpsertPolicy,
  handleUpsertProduct,
} from './callable/catalogue.js';
import {
  createFirestoreAssistantRepo,
  handleAskAssistant,
} from './callable/assistant.js';
import {
  createFirestoreClaimRepo,
  handleStartClaimDraft,
  handleSubmitClaim,
  handleUpdateClaimStatus,
} from './callable/claims.js';
import {
  createFirestoreDocumentRepo,
  handleGetDocumentUrl,
  handleGetUploadUrl,
} from './callable/documents.js';
import {
  createFirestorePrivacyRepo,
  handleDeleteMyData,
  handleExportMyData,
} from './callable/privacy.js';
import {
  createFirestoreRenewalRepo,
  handleListEligiblePlans,
  handlePurchaseRenewal,
} from './callable/renewals.js';
import {
  createFirestorePhase3Repo,
  handleAddCustomerWarranty,
  handleGetWarrantyTerms,
  handleIssueWarranty,
  handleListAuthorisedProducts,
  handleVerifyWarranty,
} from './callable/warranties.js';
import { GeminiRestClient } from './ai/client.js';
import { sendJsonWithBrotli } from './infra/compression.js';
import { buildHealthPayload, sendHealthResponse } from './infra/load_balancer.js';
import { createStructuredLogger } from './infra/logger.js';
import {
  MemoryRateLimitStore,
  RATE_LIMIT_POLICIES,
  applyRateLimitHeaders,
  checkRateLimit,
} from './infra/rate_limiter.js';
import { DEFAULT_REGION } from './infra/scaling.js';
import { parseTraceparent } from './infra/tracing.js';
import { createFirestoreAuditWriter } from './services/audit.js';
import { getDb, getFirebaseAuth } from './services/firebase.js';

const MAX_BODY_BYTES = 1 * 1024 * 1024; // 1 MB JSON limit

const HTTP_STATUS_BY_CODE: Readonly<Record<string, number>> = {
  'invalid-argument': 400,
  unauthenticated: 401,
  'permission-denied': 403,
  'not-found': 404,
  'already-exists': 409,
  aborted: 409,
  'resource-exhausted': 429,
  'deadline-exceeded': 504,
  unavailable: 503,
};

export interface AuthVerifier {
  verifyIdToken(token: string): Promise<{ uid: string; [key: string]: unknown }>;
}

export interface ApiServerDeps {
  readonly authVerifier: AuthVerifier;
  readonly handlers: Record<
    string,
    (req: { auth: { uid: string; token: Record<string, unknown> }; data: unknown }) => Promise<unknown>
  >;
  readonly publicHandlers?: Record<string, (data: unknown) => Promise<unknown>>;
  readonly rateStore?: MemoryRateLimitStore;
  readonly region?: string;
}

function readJsonBody(req: IncomingMessage): Promise<unknown> {
  return new Promise((resolve, reject) => {
    const chunks: Buffer[] = [];
    let total = 0;
    req.on('data', (chunk: Buffer) => {
      total += chunk.byteLength;
      if (total > MAX_BODY_BYTES) {
        reject(new HttpsError('invalid-argument', 'Request payload exceeds 1 MB limit.'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      const raw = Buffer.concat(chunks).toString('utf8').trim();
      if (!raw) {
        resolve({});
        return;
      }
      try {
        resolve(JSON.parse(raw));
      } catch {
        reject(new HttpsError('invalid-argument', 'Invalid JSON body.'));
      }
    });
    req.on('error', reject);
  });
}

function extractBearerToken(req: IncomingMessage): string | null {
  const header = req.headers['authorization'];
  if (!header || typeof header !== 'string') return null;
  const match = /^Bearer\s+(\S+)$/i.exec(header.trim());
  return match?.[1] ?? null;
}

function setCorsHeaders(req: IncomingMessage, res: ServerResponse): void {
  const origin = req.headers['origin'];
  const allowedOrigin = process.env['CORS_ORIGIN']?.trim();
  if (allowedOrigin && typeof origin === 'string' && origin === allowedOrigin) {
    res.setHeader('Access-Control-Allow-Origin', allowedOrigin);
  } else if (!allowedOrigin && typeof origin === 'string' && /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
  }
  res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type, Idempotency-Key, traceparent');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Vary', 'Origin, Accept-Encoding');
}

function makeAdapterRes(res: ServerResponse) {
  return {
    status(code: number) {
      res.statusCode = code;
      return this;
    },
    setHeader(name: string, value: string) {
      res.setHeader(name, value);
    },
    send(body: Buffer | string) {
      res.end(body);
    },
  };
}

/** Creates the standalone Node.js HTTP server wrapping TrustTag's Firebase handlers. */
export function createTrustTagHttpServer(deps: ApiServerDeps) {
  const logger = createStructuredLogger({ service: 'trusttag-http-api' });
  const rateStore = deps.rateStore ?? new MemoryRateLimitStore();
  const region = deps.region ?? DEFAULT_REGION;

  return createServer(async (req, res) => {
    setCorsHeaders(req, res);
    const adapterRes = makeAdapterRes(res);

    if (req.method === 'OPTIONS') {
      res.statusCode = 204;
      res.end();
      return;
    }

    const urlPath = (req.url ?? '/').split('?')[0] ?? '/';

    // Load-balancer / uptime readiness probe (no auth required, zero secrets).
    if (req.method === 'GET' && (urlPath === '/healthz' || urlPath === '/readyz')) {
      const payload = buildHealthPayload({
        service: 'trusttag-api',
        region,
        checks: { api: { ok: true } },
      });
      sendHealthResponse(adapterRes, payload);
      return;
    }

    if (req.method !== 'POST' || !urlPath.startsWith('/api/')) {
      await sendJsonWithBrotli(req, adapterRes, { error: 'Not found' }, 404);
      return;
    }

    const fnName = urlPath.slice('/api/'.length);
    const publicHandler = deps.publicHandlers?.[fnName];
    const handler = deps.handlers[fnName];
    if (!publicHandler && !handler) {
      await sendJsonWithBrotli(req, adapterRes, { error: `Unknown endpoint: ${fnName}` }, 404);
      return;
    }

    const trace = parseTraceparent(
      typeof req.headers['traceparent'] === 'string' ? req.headers['traceparent'] : undefined,
    );
    const reqLogger = logger.child({ ...(trace ? { requestId: trace.traceId } : {}) });

    const ipKey = req.socket.remoteAddress ?? 'unknown';
    const rlPolicy = publicHandler ? RATE_LIMIT_POLICIES.publicQr : RATE_LIMIT_POLICIES.defaultCallable;
    const rl = await checkRateLimit(rateStore, rlPolicy, ipKey);
    applyRateLimitHeaders(adapterRes, rl);
    if (!rl.allowed) {
      await sendJsonWithBrotli(
        req,
        adapterRes,
        { code: 'resource-exhausted', message: 'Rate limit exceeded.' },
        429,
      );
      return;
    }

    if (publicHandler) {
      try {
        const body = await readJsonBody(req);
        const result = await publicHandler(body);
        await sendJsonWithBrotli(req, adapterRes, { result }, 200);
      } catch (err) {
        if (err instanceof HttpsError) {
          const status = HTTP_STATUS_BY_CODE[err.code] ?? 400;
          await sendJsonWithBrotli(req, adapterRes, { code: err.code, message: err.message }, status);
          return;
        }
        reqLogger.error('public_api_error', `${fnName} failed`, { error: err });
        await sendJsonWithBrotli(req, adapterRes, { code: 'internal', message: 'Internal server error.' }, 500);
      }
      return;
    }

    if (!handler) {
      await sendJsonWithBrotli(req, adapterRes, { error: `Unknown endpoint: ${fnName}` }, 404);
      return;
    }

    const token = extractBearerToken(req);
    if (!token) {
      await sendJsonWithBrotli(
        req,
        adapterRes,
        { code: 'unauthenticated', message: 'Missing Bearer Firebase ID token.' },
        401,
      );
      return;
    }

    try {
      const decoded = await deps.authVerifier.verifyIdToken(token);
      const body = await readJsonBody(req);
      const result = await handler({
        auth: { uid: decoded.uid, token: decoded },
        data: body,
      });
      await sendJsonWithBrotli(req, adapterRes, { result }, 200);
    } catch (err) {
      if (err instanceof HttpsError) {
        const status = HTTP_STATUS_BY_CODE[err.code] ?? 400;
        reqLogger.warn('api_rejected', `${fnName} rejected`, { code: err.code });
        await sendJsonWithBrotli(req, adapterRes, { code: err.code, message: err.message }, status);
        return;
      }
      reqLogger.error('api_error', `${fnName} failed`, { error: err });
      await sendJsonWithBrotli(
        req,
        adapterRes,
        { code: 'internal', message: 'Internal server error.' },
        500,
      );
    }
  });
}

function buildDefaultProductionDeps(): ApiServerDeps {
  const db = getDb();
  const auth = getFirebaseAuth();
  const audit = createFirestoreAuditWriter(db);
  const phase1Repo = createFirestorePhase1Repo();
  const phase2Repo = createFirestorePhase2Repo();
  const phase3Repo = createFirestorePhase3Repo();
  const assistantRepo = createFirestoreAssistantRepo();
  const claimRepo = createFirestoreClaimRepo();
  const renewalRepo = createFirestoreRenewalRepo();
  const privacyRepo = createFirestorePrivacyRepo();
  const documentRepo = createFirestoreDocumentRepo();
  const geminiKey = process.env['GEMINI_API_KEY']?.trim();
  const model = geminiKey ? new GeminiRestClient({ apiKey: geminiKey }) : null;

  return {
    authVerifier: auth,
    publicHandlers: {
      verifyWarranty: (data) => handleVerifyWarranty(data, { repo: phase3Repo }),
    },
    handlers: {
      // Phase 1
      registerBusiness: (req) => handleRegisterBusiness(req, { repo: phase1Repo, audit }),
      adminDecideBusiness: (req) => handleAdminDecideBusiness(req, { repo: phase1Repo, audit }),
      linkPendingWarranties: (req) => handleLinkPendingWarranties(req, { repo: phase1Repo, audit }),
      // Phase 2
      inviteRetailer: (req) => handleInviteRetailer(req, { repo: phase2Repo, audit }),
      requestAuthorisation: (req) => handleRequestAuthorisation(req, { repo: phase2Repo, audit }),
      decideAuthorisation: (req) => handleDecideAuthorisation(req, { repo: phase2Repo, audit }),
      upsertProduct: (req) => handleUpsertProduct(req, { repo: phase2Repo, audit }),
      upsertPolicy: (req) => handleUpsertPolicy(req, { repo: phase2Repo, audit }),
      upsertPlan: (req) => handleUpsertPlan(req, { repo: phase2Repo, audit }),
      // Phase 3
      issueWarranty: (req) => handleIssueWarranty(req, { repo: phase3Repo, audit }),
      addCustomerWarranty: (req) => handleAddCustomerWarranty(req, { repo: phase3Repo, audit }),
      listAuthorisedProducts: (req) => handleListAuthorisedProducts(req, { repo: phase3Repo, audit }),
      getWarrantyTerms: (req) => handleGetWarrantyTerms(req, { repo: phase3Repo, audit }),
      getUploadUrl: (req) => handleGetUploadUrl(req, { repo: documentRepo, audit }),
      getDocumentUrl: (req) => handleGetDocumentUrl(req, { repo: documentRepo, audit }),
      // Phase 5
      askAssistant: (req) => handleAskAssistant(req, { repo: assistantRepo, model }),
      // Phase 6
      startClaimDraft: (req) => handleStartClaimDraft(req, { repo: claimRepo, audit, model }),
      submitClaim: (req) => handleSubmitClaim(req, { repo: claimRepo, audit }),
      updateClaimStatus: (req) => handleUpdateClaimStatus(req, { repo: claimRepo, audit }),
      // Phase 7
      listEligiblePlans: (req) => handleListEligiblePlans(req, { repo: renewalRepo, audit }),
      purchaseRenewal: (req) => handlePurchaseRenewal(req, { repo: renewalRepo, audit }),
      // Phase 8
      exportMyData: (req) => handleExportMyData(req, { repo: privacyRepo, audit }),
      deleteMyData: (req) => handleDeleteMyData(req, { repo: privacyRepo, audit }),
    },
  };
}

// Start server only when executed directly (`node lib/server.js`).
const isDirectRun =
  process.argv[1] !== undefined && process.argv[1].endsWith('server.js');
if (isDirectRun) {
  const port = Number.parseInt(process.env['PORT'] ?? '8080', 10);
  const server = createTrustTagHttpServer(buildDefaultProductionDeps());
  server.listen(port, () => {
    const logger = createStructuredLogger({ service: 'trusttag-http-api' });
    logger.info('server_started', `TrustTag API listening on port ${port}`, { port });
  });
}
