import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';

/** Exact role strings shared across docs, Firestore rules, Cloud Functions, and Flutter. */
export const ROLES = ['customer', 'retailer', 'manufacturer', 'admin'] as const;
export type Role = (typeof ROLES)[number];
export const roleSchema = z.enum(ROLES);

/** Exact business account verification states from `docs/03-DATA_MODEL.md`. */
export const BUSINESS_STATUSES = ['pending', 'verified', 'rejected', 'suspended'] as const;
export type BusinessStatus = (typeof BUSINESS_STATUSES)[number];
export const businessStatusSchema = z.enum(BUSINESS_STATUSES);

/** Capabilities mapped directly from `docs/06-SECURITY.md` section 2. */
export const PERMISSIONS = [
  'wallet:read_own',
  'warranty:read_issued',
  'warranty:read_brand',
  'warranty:read_all',
  'warranty:issue',
  'catalogue:manage',
  'authorisation:request',
  'authorisation:decide',
  'business:verify',
  'claim:create',
  'claim:update_status',
  'audit:read',
  'flags:manage',
] as const;
export type Permission = (typeof PERMISSIONS)[number];

interface PermissionRule {
  readonly roles: readonly Role[];
  /** Business roles (`retailer` / `manufacturer`) must have `businessStatus === 'verified'`. */
  readonly requiresVerifiedBusiness?: boolean;
}

const BUSINESS_ROLES: ReadonlySet<Role> = new Set<Role>(['retailer', 'manufacturer']);

/** Single source of truth for Cloud Functions role-based access control. */
export const PERMISSION_MATRIX: Readonly<Record<Permission, PermissionRule>> = Object.freeze({
  'wallet:read_own': { roles: ['customer'] },
  'warranty:read_issued': { roles: ['retailer'], requiresVerifiedBusiness: true },
  'warranty:read_brand': { roles: ['manufacturer'], requiresVerifiedBusiness: true },
  'warranty:read_all': { roles: ['admin'] },
  'warranty:issue': { roles: ['retailer'], requiresVerifiedBusiness: true },
  'catalogue:manage': { roles: ['manufacturer'], requiresVerifiedBusiness: true },
  'authorisation:request': { roles: ['retailer'], requiresVerifiedBusiness: true },
  'authorisation:decide': { roles: ['manufacturer'], requiresVerifiedBusiness: true },
  'business:verify': { roles: ['admin'] },
  'claim:create': { roles: ['customer'] },
  'claim:update_status': { roles: ['manufacturer'], requiresVerifiedBusiness: true },
  'audit:read': { roles: ['admin'] },
  'flags:manage': { roles: ['admin'] },
});

/** Subset of Firebase callable `request.auth` needed for RBAC evaluation. */
export interface CallableAuthLike {
  uid: string;
  token: Record<string, unknown>;
}

/** Verified identity extracted strictly from Firebase Auth custom claims. */
export interface AuthContext {
  readonly uid: string;
  readonly role: Role;
  readonly businessId?: string;
  readonly businessStatus?: BusinessStatus;
}

export class RbacError extends HttpsError {
  constructor(code: 'unauthenticated' | 'permission-denied', message: string) {
    super(code, message);
    this.name = 'RbacError';
  }
}

/**
 * Extracts a trusted `AuthContext` solely from Firebase Auth custom claims.
 * Never read `role` or `businessId` from client request payloads.
 *
 * Pass `verifiedBusinessStatus` loaded server-side from Firestore when checking
 * business permissions so suspended/pending accounts are blocked immediately
 * even before their ID token refreshes.
 */
export function extractAuthContext(
  auth: CallableAuthLike | undefined | null,
  verifiedBusinessStatus?: BusinessStatus,
): AuthContext {
  if (!auth || typeof auth.uid !== 'string' || auth.uid.length === 0) {
    throw new RbacError('unauthenticated', 'Authentication is required.');
  }

  const parsedRole = roleSchema.safeParse(auth.token['role']);
  if (!parsedRole.success) {
    throw new RbacError('permission-denied', 'Account does not have a valid role claim.');
  }

  const rawBusinessId = auth.token['businessId'];
  const businessId =
    typeof rawBusinessId === 'string' && rawBusinessId.trim().length > 0
      ? rawBusinessId.trim()
      : undefined;

  return {
    uid: auth.uid,
    role: parsedRole.data,
    ...(businessId !== undefined ? { businessId } : {}),
    ...(verifiedBusinessStatus !== undefined ? { businessStatus: verifiedBusinessStatus } : {}),
  };
}

/** Pure predicate checking whether `ctx` satisfies `permission`. */
export function hasPermission(ctx: AuthContext, permission: Permission): boolean {
  const rule = PERMISSION_MATRIX[permission];
  if (!rule.roles.includes(ctx.role)) {
    return false;
  }

  if (rule.requiresVerifiedBusiness && BUSINESS_ROLES.has(ctx.role)) {
    return Boolean(ctx.businessId) && ctx.businessStatus === 'verified';
  }

  return true;
}

/** Asserts that `ctx.role` is one of `allowedRoles`. */
export function requireRole(ctx: AuthContext, allowedRoles: readonly Role[]): void {
  if (!allowedRoles.includes(ctx.role)) {
    throw new RbacError('permission-denied', 'You do not have permission for this action.');
  }
}

/** Asserts that `ctx` holds `permission` (and verified status for business permissions). */
export function requirePermission(ctx: AuthContext, permission: Permission): void {
  if (!hasPermission(ctx, permission)) {
    throw new RbacError('permission-denied', 'You do not have permission for this action.');
  }
}

/**
 * Ownership guard preventing IDOR access: allows only the resource owner
 * (`ctx.uid === ownerUid`) or an `admin` (when `allowAdmin` is true).
 */
export function requireOwnership(
  ctx: AuthContext,
  ownerUid: string,
  options: { allowAdmin?: boolean } = {},
): void {
  const allowAdmin = options.allowAdmin ?? true;
  if (ctx.uid === ownerUid) return;
  if (allowAdmin && ctx.role === 'admin') return;
  throw new RbacError('permission-denied', 'You do not have access to this record.');
}

/**
 * Tenant/business boundary guard ensuring a retailer or manufacturer can only
 * access records belonging to their own `businessId` (unless admin).
 */
export function requireBusinessScope(
  ctx: AuthContext,
  resourceBusinessId: string,
  options: { allowAdmin?: boolean } = {},
): void {
  const allowAdmin = options.allowAdmin ?? true;
  if (allowAdmin && ctx.role === 'admin') return;
  if (
    BUSINESS_ROLES.has(ctx.role) &&
    ctx.businessStatus === 'verified' &&
    ctx.businessId !== undefined &&
    ctx.businessId === resourceBusinessId
  ) {
    return;
  }
  throw new RbacError('permission-denied', 'Business scope does not match this record.');
}

export interface RbacCheckOptions {
  permission?: Permission;
  roles?: readonly Role[];
  ownerUid?: string;
  businessId?: string;
  allowAdmin?: boolean;
  /** Server-fetched `retailers/{id}.status` or `manufacturers/{id}.status`. */
  businessStatus?: BusinessStatus;
}

/**
 * Defense-in-depth guard for Cloud Functions callables:
 * authenticate -> validate custom role claim -> check role/permission -> check ownership/scope.
 */
export function enforceRbac(
  auth: CallableAuthLike | undefined | null,
  options: RbacCheckOptions,
): AuthContext {
  const ctx = extractAuthContext(auth, options.businessStatus);
  if (options.roles !== undefined) {
    requireRole(ctx, options.roles);
  }
  if (options.permission !== undefined) {
    requirePermission(ctx, options.permission);
  }
  if (options.ownerUid !== undefined) {
    requireOwnership(ctx, options.ownerUid, { allowAdmin: options.allowAdmin });
  }
  if (options.businessId !== undefined) {
    requireBusinessScope(ctx, options.businessId, { allowAdmin: options.allowAdmin });
  }
  return ctx;
}
