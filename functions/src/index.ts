/**
 * TrustTag Cloud Functions entry point.
 * Exports all 24 callable endpoints, scheduled automation triggers, and shared infrastructure.
 */

export {
  CACHE_TTL,
  MemoryCacheClient,
  RedisCacheClient,
  cacheKeys,
  createCacheFromEnv,
  getOrSet,
  normaliseCacheText,
} from './infra/cache.js';
export type { CacheClient, RedisLike } from './infra/cache.js';

export {
  DEFAULT_PAGE_SIZE,
  MAX_PAGE_SIZE,
  decodeCursor,
  encodeCursor,
  paginateSlice,
  paginationRequestSchema,
} from './infra/pagination.js';
export type { PaginatedResult, PaginationRequest } from './infra/pagination.js';

export {
  FIRESTORE_GET_ALL_LIMIT,
  FIRESTORE_IN_QUERY_LIMIT,
  batchGetByIds,
  chunkUniqueIds,
  enrichWithBatchLookup,
} from './infra/batch.js';

export {
  BROTLI_API_QUALITY,
  BROTLI_MIN_BYTES,
  acceptsBrotli,
  compressBrotli,
  decompressBrotli,
  sendJsonWithBrotli,
} from './infra/compression.js';
export type { HttpReqLike, HttpResLike } from './infra/compression.js';

export {
  ARGON2ID_DEFAULTS,
  MAX_PASSWORD_BYTES,
  MIN_PASSWORD_LENGTH,
  getPepperFromEnv,
  hashPassword,
  needsRehash,
  passwordSchema,
  verifyPassword,
} from './infra/password.js';
export type { Argon2idCostOptions, PasswordHashOptions } from './infra/password.js';

export {
  SERVER_SECRET_NAMES,
  getOptionalSecret,
  redactSecrets,
  requireSecret,
  serverSecrets,
} from './infra/secrets.js';
export type { SecretParamLike, ServerSecretName } from './infra/secrets.js';

export {
  BUSINESS_STATUSES,
  PERMISSIONS,
  PERMISSION_MATRIX,
  ROLES,
  RbacError,
  businessStatusSchema,
  enforceRbac,
  extractAuthContext,
  hasPermission,
  requireBusinessScope,
  requireOwnership,
  requirePermission,
  requireRole,
  roleSchema,
} from './infra/rbac.js';
export type {
  AuthContext,
  BusinessStatus,
  CallableAuthLike,
  Permission,
  RbacCheckOptions,
  Role,
} from './infra/rbac.js';

export {
  FIRESTORE_FILTER_OPS,
  MAX_IN_FILTER_VALUES,
  MAX_QUERY_DEPTH,
  assertNoInjectionKeys,
  createAllowlistedFilterSchema,
  firestoreDocIdSchema,
  parseSafeFilters,
  safeQueryTextSchema,
} from './infra/query_guard.js';
export type { FirestoreFilterOp, SafeFilterClause } from './infra/query_guard.js';

export {
  MemoryRateLimitStore,
  RATE_LIMIT_POLICIES,
  RateLimitExceededError,
  RedisRateLimitStore,
  applyRateLimitHeaders,
  buildRateLimitKey,
  checkRateLimit,
  enforceRateLimit,
  hashRateLimitSubject,
} from './infra/rate_limiter.js';
export type {
  RateLimitPolicy,
  RateLimitResult,
  RateLimitStore,
  RateLimitWindowHit,
  RedisRateLimitLike,
} from './infra/rate_limiter.js';

export {
  DEFAULT_SESSION_COOKIE_SECONDS,
  MAX_SESSION_COOKIE_SECONDS,
  SESSION_COOKIE_NAME,
  clearSecureCookie,
  clearSessionCookie,
  parseCookieHeader,
  serializeSecureCookie,
  setSessionCookie,
} from './infra/cookies.js';
export type { CookieResLike, SameSitePolicy, SecureCookieOptions } from './infra/cookies.js';

export {
  DEFAULT_COUNTER_SHARDS,
  DEFAULT_REGION,
  HARD_MAX_CONCURRENCY,
  HARD_MAX_INSTANCES,
  SCALING_PROFILES,
  applyGlobalScalingOptions,
  buildCounterShardId,
  buildGlobalScalingOptions,
  estimateMaxParallelRequests,
  pickCounterShardId,
  sumCounterShards,
} from './infra/scaling.js';
export type { ScalingProfile, ScalingProfileName } from './infra/scaling.js';

export {
  BASE_BACKOFF_MS,
  DEFAULT_MAX_ATTEMPTS,
  JOB_STATUSES,
  JOB_TYPES,
  MAX_BACKOFF_MS,
  MAX_DELAY_SECONDS,
  MAX_ERROR_LENGTH,
  MemoryJobQueueStore,
  computeBackoffMs,
  drainDueJobs,
  enqueueJob,
  enqueueJobRequestSchema,
  processNextJob,
} from './infra/job_queue.js';
export type {
  EnqueueJobRequest,
  JobHandler,
  JobHandlerMap,
  JobQueueStore,
  JobRecord,
  JobStatus,
  JobType,
  ProcessJobOutcome,
} from './infra/job_queue.js';

export {
  assertStatelessProduction,
  checkStatelessReadiness,
  createStatelessRequestContext,
  isProductionRuntime,
} from './infra/stateless.js';
export type {
  CacheBackendKind,
  JobQueueBackendKind,
  RateLimitBackendKind,
  StatelessReadinessResult,
  StatelessRequestContext,
  StatelessStoreSelection,
} from './infra/stateless.js';

export {
  DEFAULT_REGIONS,
  buildHealthPayload,
  executeWithFailover,
  orderFailoverTargets,
  selectBalancedTarget,
  sendHealthResponse,
} from './infra/load_balancer.js';
export type {
  BalancedTarget,
  BalancingStrategy,
  DependencyCheckResult,
  HealthPayload,
  HealthState,
} from './infra/load_balancer.js';

export {
  CircuitBreaker,
  CircuitOpenError,
  DEFAULT_BREAKER_CONFIGS,
} from './infra/circuit_breaker.js';
export type {
  CircuitBreakerOptions,
  CircuitBreakerSnapshot,
  CircuitState,
} from './infra/circuit_breaker.js';

export {
  DEFAULT_IDEMPOTENCY_TTL_SECONDS,
  IDEMPOTENCY_HEADER,
  IdempotencyConflictError,
  MemoryIdempotencyStore,
  buildIdempotencyStorageKey,
  computePayloadFingerprint,
  executeIdempotent,
  idempotencyKeySchema,
} from './infra/idempotency.js';
export type {
  IdempotencyRecord,
  IdempotencyStatus,
  IdempotencyStore,
  IdempotentExecutionResult,
  ReserveOutcome,
} from './infra/idempotency.js';

export {
  BACKUP_COLLECTIONS,
  DEFAULT_BACKUP_PREFIX,
  DEFAULT_BACKUP_RETENTION_DAYS,
  DEFAULT_BACKUP_SCHEDULE,
  DEFAULT_BACKUP_TIMEZONE,
  DEFAULT_MIN_KEEP_BACKUPS,
  backupConfigSchema,
  buildBackupOutputUri,
  buildFirestoreExportRequest,
  findExpiredBackups,
} from './infra/backup.js';
export type { BackupConfig, BackupEntry, FirestoreExportRequest } from './infra/backup.js';

export {
  LOG_LEVELS,
  createStructuredLogger,
  sanitizeLogValue,
} from './infra/logger.js';
export type {
  LogLevel,
  LogMeta,
  LogSink,
  LoggerOptions,
  StructuredLogEntry,
  StructuredLogger,
} from './infra/logger.js';

export {
  InMemorySpanExporter,
  StructuredLogSpanExporter,
  TRACEPARENT_HEADER,
  Tracer,
  cloudTraceResource,
  formatTraceparent,
  generateSpanId,
  generateTraceId,
  parseTraceparent,
} from './infra/tracing.js';
export type {
  RecordedSpan,
  Span,
  SpanExporter,
  SpanKind,
  SpanOptions,
  SpanStatusCode,
  TraceContext,
} from './infra/tracing.js';

export {
  API_TIMEOUTS_MS,
  ApiTimeoutError,
  createTimeoutSignal,
  withTimeout,
} from './infra/timeout.js';
export type { ApiTimeoutName } from './infra/timeout.js';

export {
  DEFAULT_ROLLBACK_THRESHOLDS,
  buildCloudRunRollbackCommand,
  evaluateHealthWindow,
  runCanaryWithAutoRollback,
} from './infra/rollback.js';
export type {
  CanaryRollbackResult,
  HealthMetricsSample,
  RollbackEvaluation,
  RollbackReason,
  RollbackThresholds,
} from './infra/rollback.js';

export {
  DEFAULT_LATENCY_BUDGETS_MS,
  DEFAULT_MAX_LATENCY_SAMPLES,
  LatencyWindowMonitor,
  computePercentile,
  measureApiLatency,
} from './infra/latency_monitor.js';
export type { LatencySummary } from './infra/latency_monitor.js';

// Phase 1 Cloud Functions (Auth, Roles & Business Verification)
export {
  adminDecideBusiness,
  linkPendingWarranties,
  registerBusiness,
} from './callable/auth.js';

// Phase 2 Cloud Functions (Authorisation & Catalogue)
export {
  decideAuthorisation,
  inviteRetailer,
  requestAuthorisation,
  upsertPlan,
  upsertPolicy,
  upsertProduct,
} from './callable/catalogue.js';

// Phase 3 Cloud Functions (Live Automated Warranty Issuance & Wallet)
export {
  addCustomerWarranty,
  getWarrantyTerms,
  issueWarranty,
  listAuthorisedProducts,
  verifyWarranty,
} from './callable/warranties.js';

// Document upload & signed read URLs (24/24 endpoints complete)
export {
  getDocumentUrl,
  getUploadUrl,
} from './callable/documents.js';

// Phase 4 Scheduled Automation
export {
  dailyExpiryReminders,
  dailyHousekeeping,
} from './services/automation.js';

// Phase 5 AI Assistant
export { askAssistant } from './callable/assistant.js';

// Phase 6 Claims & Claim Agent
export {
  startClaimDraft,
  submitClaim,
  updateClaimStatus,
} from './callable/claims.js';

// Phase 7 Renewals & Extensions
export {
  listEligiblePlans,
  purchaseRenewal,
} from './callable/renewals.js';

// Phase 8 Privacy (DPDP)
export {
  deleteMyData,
  exportMyData,
} from './callable/privacy.js';
