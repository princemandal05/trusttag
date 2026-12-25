import { describe, expect, it, vi } from 'vitest';

import { addMonthsClamped, isFutureDate } from '../../src/domain/dates.js';
import { matchesSerialFormat, normaliseSerial, serialRegistryId } from '../../src/domain/serial.js';
import {
  BACKUP_COLLECTIONS,
  CircuitBreaker,
  InMemorySpanExporter,
  MemoryCacheClient,
  MemoryIdempotencyStore,
  MemoryJobQueueStore,
  MemoryRateLimitStore,
  RATE_LIMIT_POLICIES,
  RbacError,
  RateLimitExceededError,
  StructuredLogSpanExporter,
  Tracer,
  applyRateLimitHeaders,
  assertNoInjectionKeys,
  buildFirestoreExportRequest,
  checkStatelessReadiness,
  clearSecureCookie,
  createStructuredLogger,
  decompressBrotli,
  drainDueJobs,
  enforceRateLimit,
  enforceRbac,
  enqueueJob,
  executeIdempotent,
  executeWithFailover,
  findExpiredBackups,
  firestoreDocIdSchema,
  getOrSet,
  hashPassword,
  needsRehash,
  parseCookieHeader,
  parseTraceparent,
  sendJsonWithBrotli,
  serializeSecureCookie,
  verifyPassword,
  withTimeout,
  type BalancedTarget,
  type HttpResLike,
  type StructuredLogEntry,
} from '../../src/index.js';

function createCaptureRes() {
  const headers = new Map<string, string>();
  let statusCode = 200;
  let body: Buffer | string | undefined;
  const res: HttpResLike = {
    status(code: number) {
      statusCode = code;
      return res;
    },
    setHeader(name: string, value: string) {
      headers.set(name.toLowerCase(), value);
    },
    send(payload: Buffer | string) {
      body = payload;
    },
  };
  return {
    res,
    headers,
    getStatus: () => statusCode,
    getBody: () => body,
  };
}

describe('integration: end-to-end backend infrastructure pipeline', () => {
  it('chains RBAC, rate limit, query guard, idempotency, timeout, cache, queue, tracing, logging, and Brotli', async () => {
    const fixedNow = new Date('2026-12-25T06:00:00.000Z');
    const fixedNowMs = fixedNow.getTime();
    const cache = new MemoryCacheClient(() => fixedNowMs);
    const rateStore = new MemoryRateLimitStore();
    const idempotencyStore = new MemoryIdempotencyStore();
    const jobStore = new MemoryJobQueueStore();
    const logEntries: StructuredLogEntry[] = [];
    const logger = createStructuredLogger({
      service: 'trusttag-api',
      nowIso: () => fixedNow.toISOString(),
      sink: (_line, entry) => logEntries.push(entry),
    });
    const spanExporter = new InMemorySpanExporter();
    const tracer = new Tracer({
      serviceName: 'trusttag-api',
      exporter: spanExporter,
      nowMs: () => fixedNowMs,
    });
    const parsedParent = parseTraceparent(
      '00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01',
    );
    if (!parsedParent) throw new Error('expected valid parent trace');
    const parentTrace = parsedParent;

    let writeCount = 0;

    async function handleIssueWarranty(input: {
      auth: { uid: string; token: Record<string, unknown> };
      businessStatus: 'verified' | 'pending';
      idempotencyKey: string;
      payload: {
        productId: string;
        serial: string;
        purchaseDate: string;
        customerPhone: string;
      };
    }) {
      return tracer.withSpan(
        'issueWarranty',
        async (rootSpan) => {
          const ctx = enforceRbac(input.auth, {
            permission: 'warranty:issue',
            businessId: 'shop-1',
            businessStatus: input.businessStatus,
          });
          const reqLogger = logger.child({
            requestId: 'req-int-01',
            uid: ctx.uid,
            role: ctx.role,
          });

          await enforceRateLimit(rateStore, RATE_LIMIT_POLICIES.warrantyIssue, ctx.uid, fixedNowMs);
          assertNoInjectionKeys(input.payload);
          const productId = firestoreDocIdSchema.parse(input.payload.productId);
          const serial = normaliseSerial(input.payload.serial);

          const execution = await executeIdempotent(
            idempotencyStore,
            {
              scope: 'issue_warranty',
              key: input.idempotencyKey,
              payload: { productId, serial, purchaseDate: input.payload.purchaseDate },
              nowMs: fixedNowMs,
            },
            async () =>
              withTimeout(
                async () => {
                  const { value: product } = await getOrSet(
                    cache,
                    `tt:product:${productId}`,
                    600,
                    async () => ({
                      id: productId,
                      manufacturerId: 'mfg-aster',
                      serialPattern: '^AS-[0-9]{6}$',
                      months: 24,
                    }),
                  );

                  if (!matchesSerialFormat(serial, product.serialPattern)) {
                    throw new Error('SERIAL_FORMAT_INVALID');
                  }
                  if (isFutureDate(input.payload.purchaseDate, fixedNow)) {
                    throw new Error('PURCHASE_DATE_INVALID');
                  }

                  writeCount += 1;
                  const expiresOn = addMonthsClamped(input.payload.purchaseDate, product.months);
                  const registryId = serialRegistryId(product.manufacturerId, serial);

                  await enqueueJob(
                    jobStore,
                    {
                      type: 'pending_warranty_link',
                      payload: { registryId },
                      idempotencyKey: `link:${registryId}`,
                    },
                    fixedNowMs,
                  );

                  return {
                    warrantyId: `wt-${writeCount}`,
                    registryId,
                    expiresOn,
                    verificationLevel: 'brand_verified',
                    // Pad summary metadata so Brotli threshold (>= 1 KB) is exercised in the same flow.
                    notes: Array.from({ length: 40 }, (_, i) => `Policy clause verification ${i}`),
                  };
                },
                5_000,
                'issue_warranty',
              ),
          );

          rootSpan.setAttribute('replayed', execution.replayed);
          rootSpan.setAttribute('phone', input.payload.customerPhone);
          reqLogger.info('warranty_issued', `Processed for ${input.payload.customerPhone}`, {
            warrantyId: execution.value.warrantyId,
            replayed: execution.replayed,
            phone: input.payload.customerPhone,
          });
          return execution;
        },
        { kind: 'SERVER', parent: parentTrace },
      );
    }

    const basePayload = {
      productId: 'prod-wm-1',
      serial: ' as-123456 ',
      purchaseDate: '2026-12-25',
      customerPhone: '+919876543210',
    };

    // 1. First valid call executes write + enqueues async link job.
    const first = await handleIssueWarranty({
      auth: { uid: 'ret-1', token: { role: 'retailer', businessId: 'shop-1' } },
      businessStatus: 'verified',
      idempotencyKey: 'idem-issue-0001',
      payload: basePayload,
    });
    expect(first.replayed).toBe(false);
    expect(first.value.expiresOn).toBe('2028-12-25');
    expect(first.value.registryId).toBe('mfg-aster__AS-123456');
    expect(writeCount).toBe(1);

    // 2. Retry with identical key replays response without duplicating writes or jobs.
    const replay = await handleIssueWarranty({
      auth: { uid: 'ret-1', token: { role: 'retailer', businessId: 'shop-1' } },
      businessStatus: 'verified',
      idempotencyKey: 'idem-issue-0001',
      payload: basePayload,
    });
    expect(replay.replayed).toBe(true);
    expect(replay.value.warrantyId).toBe('wt-1');
    expect(writeCount).toBe(1);

    // 3. Reusing the key with a different serial is rejected as a conflict.
    await expect(
      handleIssueWarranty({
        auth: { uid: 'ret-1', token: { role: 'retailer', businessId: 'shop-1' } },
        businessStatus: 'verified',
        idempotencyKey: 'idem-issue-0001',
        payload: { ...basePayload, serial: 'AS-999999' },
      }),
    ).rejects.toThrow(/different request payload/i);

    // 4. Pending retailer is blocked by RBAC before touching business logic.
    await expect(
      handleIssueWarranty({
        auth: { uid: 'ret-2', token: { role: 'retailer', businessId: 'shop-1' } },
        businessStatus: 'pending',
        idempotencyKey: 'idem-issue-0002',
        payload: basePayload,
      }),
    ).rejects.toBeInstanceOf(RbacError);

    // 5. Async background queue drains the enqueued job exactly once.
    const jobHandler = vi.fn().mockResolvedValue(undefined);
    const jobOutcomes = await drainDueJobs(
      jobStore,
      { pending_warranty_link: jobHandler },
      { nowMs: fixedNowMs },
    );
    expect(jobOutcomes).toHaveLength(1);
    expect(jobOutcomes[0]?.status).toBe('completed');
    expect(jobHandler).toHaveBeenCalledTimes(1);

    // 6. Logs and traces kept parent correlation and scrubbed raw phone numbers.
    expect(JSON.stringify(logEntries)).not.toContain('9876543210');
    expect(JSON.stringify(spanExporter.spans)).not.toContain('9876543210');
    expect(spanExporter.spans[0]?.traceId).toBe(parentTrace.traceId);

    // 7. Large JSON response compresses with Brotli cleanly.
    const capture = createCaptureRes();
    const compressionStats = await sendJsonWithBrotli(
      { headers: { 'accept-encoding': 'gzip, br' } },
      capture.res,
      first.value,
    );
    expect(compressionStats.compressed).toBe(true);
    expect(capture.headers.get('content-encoding')).toBe('br');
    const decoded = (await decompressBrotli(capture.getBody() as Buffer)).toString('utf8');
    expect(JSON.parse(decoded)).toEqual(first.value);
  });

  it('integrates rate limiting headers, circuit breaker fallback, failover, cookies, Argon2id, backups, and stateless checks', async () => {
    // Rate limiter + headers
    const rlStore = new MemoryRateLimitStore();
    const policy = { bucket: 'public_qr', maxRequests: 1, windowSeconds: 60 };
    const t0 = 1_700_000_000_000;
    await enforceRateLimit(rlStore, policy, '203.0.113.9', t0);
    await expect(enforceRateLimit(rlStore, policy, '203.0.113.9', t0 + 1_000)).rejects.toSatisfy(
      (err: unknown) => err instanceof RateLimitExceededError && err.retryAfterSeconds === 59,
    );
    const capture = createCaptureRes();
    applyRateLimitHeaders(capture.res, {
      allowed: false,
      limit: 1,
      remaining: 0,
      resetAtMs: t0 + 60_000,
      retryAfterSeconds: 59,
    });
    expect(capture.headers.get('retry-after')).toBe('59');

    // Circuit breaker + log span exporter
    const logEntries: StructuredLogEntry[] = [];
    const logger = createStructuredLogger({
      service: 'trusttag-ai',
      sink: (_line, entry) => logEntries.push(entry),
    });
    const tracer = new Tracer({
      serviceName: 'trusttag-ai',
      exporter: new StructuredLogSpanExporter(logger),
    });
    const breaker = new CircuitBreaker({ name: 'gemini_api', failureThreshold: 1, resetTimeoutMs: 5_000 });
    await expect(
      tracer.withSpan('ai_call', () =>
        breaker.execute(async () => {
          throw new Error('Gemini 503');
        }),
      ),
    ).rejects.toThrow('Gemini 503');
    const fallback = await breaker.execute(
      async () => 'should-not-run',
      () => 'safe-fallback',
    );
    expect(fallback).toBe('safe-fallback');
    expect(logEntries.some((e) => e.severity === 'ERROR')).toBe(true);

    // Multi-region failover
    const regions: BalancedTarget[] = [
      { id: 'mum', region: 'asia-south1', baseUrl: 'https://mum.example', healthy: true, latencyMs: 12 },
      { id: 'del', region: 'asia-south2', baseUrl: 'https://del.example', healthy: true, latencyMs: 30 },
    ];
    const failover = await executeWithFailover(
      regions,
      async (t) => {
        if (t.id === 'mum') throw new Error('503');
        return `served-by-${t.region}`;
      },
      { strategy: 'least_latency' },
    );
    expect(failover.result).toBe('served-by-asia-south2');
    expect(failover.attempts).toBe(2);

    // Argon2id + hardened cookies
    const hash = await hashPassword('TrustTag-Integration-99!');
    expect(await verifyPassword('TrustTag-Integration-99!', hash)).toBe(true);
    expect(needsRehash(hash)).toBe(false);
    const setCookie = serializeSecureCookie('__Host-tt_session', 'tok_xyz');
    expect(setCookie).toContain('HttpOnly; Secure');
    expect(parseCookieHeader('__Host-tt_session=tok_xyz; theme=dark').get('__Host-tt_session')).toBe(
      'tok_xyz',
    );
    expect(clearSecureCookie('__Host-tt_session')).toContain('Max-Age=0');

    // Backups + statelessness readiness
    const exportReq = buildFirestoreExportRequest(
      { projectId: 'trusttag-test', bucket: 'trusttag-backups' },
      new Date('2026-12-25T02:00:00.000Z'),
    );
    expect(exportReq.collectionIds).toEqual([...BACKUP_COLLECTIONS]);
    expect(
      findExpiredBackups(
        [
          { prefix: 'p1', createdAtMs: t0 - 40 * 86_400_000 },
          { prefix: 'p2', createdAtMs: t0 - 35 * 86_400_000 },
          { prefix: 'p3', createdAtMs: t0 - 5 * 86_400_000 },
          { prefix: 'p4', createdAtMs: t0 - 1 * 86_400_000 },
        ],
        30,
        t0,
        3,
      ).map((b) => b.prefix),
    ).toEqual(['p1']);
    expect(
      checkStatelessReadiness(
        { cache: 'redis', rateLimiter: 'redis', jobQueue: 'firestore' },
        { NODE_ENV: 'production' },
      ).ok,
    ).toBe(true);
  });
});
