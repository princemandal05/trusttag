import { HttpsError } from 'firebase-functions/v2/https';
import type { z } from 'zod';

import { createStructuredLogger, type StructuredLogger } from '../infra/logger.js';
import { assertNoInjectionKeys } from '../infra/query_guard.js';
import {
  extractAuthContext,
  requirePermission,
  requireRole,
  type AuthContext,
  type BusinessStatus,
  type CallableAuthLike,
  type Permission,
  type Role,
} from '../infra/rbac.js';
import { createStatelessRequestContext } from '../infra/stateless.js';
import { API_TIMEOUTS_MS, withTimeout } from '../infra/timeout.js';

export interface PipelineOptions<TSchema extends z.ZodTypeAny> {
  readonly name: string;
  readonly schema: TSchema;
  /** Pass `roles: 'any_authenticated'` for onboarding endpoints like `registerBusiness`. */
  readonly roles: readonly Role[] | 'any_authenticated';
  readonly permission?: Permission;
  readonly timeoutMs?: number;
  readonly loadBusinessStatus?: (ctx: AuthContext) => Promise<BusinessStatus | undefined>;
  readonly logger?: StructuredLogger;
}

export interface PipelineContext<TInput> {
  readonly requestId: string;
  readonly uid: string;
  readonly role: Role | null;
  readonly auth: CallableAuthLike;
  readonly authContext: AuthContext | null;
  readonly input: TInput;
  readonly logger: StructuredLogger;
}

function mapZodError(error: z.ZodError): HttpsError {
  const first = error.issues[0];
  const field = first?.path.join('.') || 'input';
  const reason = first?.message || 'Invalid request payload';
  return new HttpsError('invalid-argument', `${field}: ${reason}`, { field });
}

/**
 * Standard Cloud Functions callable pipeline:
 * authenticate -> check role/permission -> guard injection keys -> zod validate
 * -> execute with timeout -> emit privacy-safe structured logs.
 */
export async function runCallablePipeline<TSchema extends z.ZodTypeAny, TOut>(
  request: { auth?: CallableAuthLike | null; data: unknown },
  options: PipelineOptions<TSchema>,
  handler: (ctx: PipelineContext<z.infer<TSchema>>) => Promise<TOut>,
): Promise<TOut> {
  const baseLogger =
    options.logger ?? createStructuredLogger({ service: 'trusttag-functions' });
  const reqCtx = createStatelessRequestContext();

  if (!request.auth || typeof request.auth.uid !== 'string' || request.auth.uid.length === 0) {
    throw new HttpsError('unauthenticated', 'Authentication is required.');
  }

  let authContext: AuthContext | null = null;
  let role: Role | null = null;

  if (options.roles !== 'any_authenticated') {
    authContext = extractAuthContext(request.auth);
    requireRole(authContext, options.roles);
    if (options.loadBusinessStatus) {
      const status = await options.loadBusinessStatus(authContext);
      authContext = extractAuthContext(request.auth, status);
    }
    if (options.permission) {
      requirePermission(authContext, options.permission);
    }
    role = authContext.role;
  }

  const reqLogger = baseLogger.child({
    requestId: reqCtx.requestId,
    uid: request.auth.uid,
    ...(role !== null ? { role } : {}),
  });

  try {
    assertNoInjectionKeys(request.data ?? {});
  } catch (err) {
    throw new HttpsError(
      'invalid-argument',
      err instanceof Error ? err.message : 'Invalid request payload',
    );
  }

  const parsed = options.schema.safeParse(request.data ?? {});
  if (!parsed.success) {
    throw mapZodError(parsed.error);
  }

  const startedAtMs = Date.now();
  try {
    const result = await withTimeout(
      () =>
        handler({
          requestId: reqCtx.requestId,
          uid: request.auth?.uid ?? '',
          role,
          auth: request.auth as CallableAuthLike,
          authContext,
          input: parsed.data as z.infer<TSchema>,
          logger: reqLogger,
        }),
      options.timeoutMs ?? API_TIMEOUTS_MS.writeTransaction,
      options.name,
    );
    reqLogger.info(`${options.name}_ok`, `${options.name} completed`, {
      durationMs: Date.now() - startedAtMs,
    });
    return result;
  } catch (err) {
    if (err instanceof HttpsError) {
      reqLogger.warn(`${options.name}_rejected`, `${options.name} rejected`, {
        code: err.code,
        durationMs: Date.now() - startedAtMs,
      });
      throw err;
    }
    reqLogger.error(`${options.name}_failed`, `${options.name} failed`, {
      error: err,
      durationMs: Date.now() - startedAtMs,
    });
    throw new HttpsError('internal', 'Request could not be completed. Please try again.');
  }
}
