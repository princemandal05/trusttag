import { describe, expect, it } from 'vitest';

import {
  PERMISSIONS,
  RbacError,
  enforceRbac,
  extractAuthContext,
  hasPermission,
  requireBusinessScope,
  requireOwnership,
  requirePermission,
  requireRole,
  type AuthContext,
  type Permission,
} from '../src/infra/rbac.js';

const customerCtx: AuthContext = { uid: 'cust-1', role: 'customer' };
const verifiedRetailerCtx: AuthContext = {
  uid: 'ret-1',
  role: 'retailer',
  businessId: 'shop-1',
  businessStatus: 'verified',
};
const pendingRetailerCtx: AuthContext = {
  uid: 'ret-2',
  role: 'retailer',
  businessId: 'shop-2',
  businessStatus: 'pending',
};
const verifiedMfrCtx: AuthContext = {
  uid: 'mfr-1',
  role: 'manufacturer',
  businessId: 'brand-1',
  businessStatus: 'verified',
};
const suspendedMfrCtx: AuthContext = {
  uid: 'mfr-2',
  role: 'manufacturer',
  businessId: 'brand-2',
  businessStatus: 'suspended',
};
const adminCtx: AuthContext = { uid: 'adm-1', role: 'admin' };

describe('extractAuthContext', () => {
  it('rejects unauthenticated requests with unauthenticated RbacError', () => {
    expect(() => extractAuthContext(undefined)).toThrowError(RbacError);
    try {
      extractAuthContext(null);
    } catch (err) {
      expect(err).toBeInstanceOf(RbacError);
      expect((err as RbacError).code).toBe('unauthenticated');
    }
  });

  it('rejects missing or unknown role custom claims', () => {
    expect(() => extractAuthContext({ uid: 'u1', token: {} })).toThrow(/role claim/i);
    expect(() => extractAuthContext({ uid: 'u1', token: { role: 'superadmin' } })).toThrow(
      /role claim/i,
    );
  });

  it('extracts role and businessId strictly from token claims', () => {
    const ctx = extractAuthContext(
      { uid: 'u1', token: { role: 'retailer', businessId: ' shop-9 ' } },
      'verified',
    );
    expect(ctx).toEqual({
      uid: 'u1',
      role: 'retailer',
      businessId: 'shop-9',
      businessStatus: 'verified',
    });
  });
});

describe('hasPermission matrix', () => {
  const expected: Record<Permission, { allowed: AuthContext[]; denied: AuthContext[] }> = {
    'wallet:read_own': {
      allowed: [customerCtx],
      denied: [verifiedRetailerCtx, verifiedMfrCtx, adminCtx],
    },
    'warranty:read_issued': {
      allowed: [verifiedRetailerCtx],
      denied: [customerCtx, pendingRetailerCtx, verifiedMfrCtx, adminCtx],
    },
    'warranty:read_brand': {
      allowed: [verifiedMfrCtx],
      denied: [customerCtx, verifiedRetailerCtx, suspendedMfrCtx, adminCtx],
    },
    'warranty:read_all': {
      allowed: [adminCtx],
      denied: [customerCtx, verifiedRetailerCtx, verifiedMfrCtx],
    },
    'warranty:issue': {
      allowed: [verifiedRetailerCtx],
      denied: [customerCtx, pendingRetailerCtx, verifiedMfrCtx, adminCtx],
    },
    'catalogue:manage': {
      allowed: [verifiedMfrCtx],
      denied: [customerCtx, verifiedRetailerCtx, suspendedMfrCtx, adminCtx],
    },
    'authorisation:request': {
      allowed: [verifiedRetailerCtx],
      denied: [customerCtx, pendingRetailerCtx, verifiedMfrCtx, adminCtx],
    },
    'authorisation:decide': {
      allowed: [verifiedMfrCtx],
      denied: [customerCtx, verifiedRetailerCtx, suspendedMfrCtx, adminCtx],
    },
    'business:verify': {
      allowed: [adminCtx],
      denied: [customerCtx, verifiedRetailerCtx, verifiedMfrCtx],
    },
    'claim:create': {
      allowed: [customerCtx],
      denied: [verifiedRetailerCtx, verifiedMfrCtx, adminCtx],
    },
    'claim:update_status': {
      allowed: [verifiedMfrCtx],
      denied: [customerCtx, verifiedRetailerCtx, suspendedMfrCtx, adminCtx],
    },
    'audit:read': {
      allowed: [adminCtx],
      denied: [customerCtx, verifiedRetailerCtx, verifiedMfrCtx],
    },
    'flags:manage': {
      allowed: [adminCtx],
      denied: [customerCtx, verifiedRetailerCtx, verifiedMfrCtx],
    },
  };

  it('covers every declared permission for allowed and denied roles', () => {
    expect(Object.keys(expected).sort()).toEqual([...PERMISSIONS].sort());
    for (const permission of PERMISSIONS) {
      for (const ctx of expected[permission].allowed) {
        expect(hasPermission(ctx, permission), `${ctx.role} should have ${permission}`).toBe(true);
      }
      for (const ctx of expected[permission].denied) {
        expect(
          hasPermission(ctx, permission),
          `${ctx.role} (${ctx.businessStatus ?? 'n/a'}) must NOT have ${permission}`,
        ).toBe(false);
      }
    }
  });

  it('denies business permissions when businessId is missing even if status is verified', () => {
    const noBusinessId: AuthContext = {
      uid: 'ret-x',
      role: 'retailer',
      businessStatus: 'verified',
    };
    expect(hasPermission(noBusinessId, 'warranty:issue')).toBe(false);
  });
});

describe('guards and enforceRbac', () => {
  it('enforces ownership and prevents IDOR across customers', () => {
    expect(() => requireOwnership(customerCtx, 'cust-1')).not.toThrow();
    expect(() => requireOwnership(adminCtx, 'cust-1')).not.toThrow();
    expect(() => requireOwnership(customerCtx, 'cust-2')).toThrowError(RbacError);
    expect(() => requireOwnership(adminCtx, 'cust-1', { allowAdmin: false })).toThrowError(
      RbacError,
    );
  });

  it('enforces business scope for retailers and manufacturers', () => {
    expect(() => requireBusinessScope(verifiedRetailerCtx, 'shop-1')).not.toThrow();
    expect(() => requireBusinessScope(verifiedRetailerCtx, 'shop-other')).toThrowError(RbacError);
    expect(() => requireBusinessScope(pendingRetailerCtx, 'shop-2')).toThrowError(RbacError);
    expect(() => requireBusinessScope(adminCtx, 'shop-1')).not.toThrow();
  });

  it('throws permission-denied for requireRole and requirePermission failures', () => {
    expect(() => requireRole(customerCtx, ['admin'])).toThrowError(RbacError);
    expect(() => requirePermission(pendingRetailerCtx, 'warranty:issue')).toThrowError(RbacError);
  });

  it('chains auth, role, permission, ownership, and business scope via enforceRbac', () => {
    const ctx = enforceRbac(
      { uid: 'ret-1', token: { role: 'retailer', businessId: 'shop-1' } },
      {
        permission: 'warranty:issue',
        businessId: 'shop-1',
        businessStatus: 'verified',
      },
    );
    expect(ctx.role).toBe('retailer');

    // Suspended retailer is blocked even if token still carries businessId.
    expect(() =>
      enforceRbac(
        { uid: 'ret-1', token: { role: 'retailer', businessId: 'shop-1' } },
        {
          permission: 'warranty:issue',
          businessId: 'shop-1',
          businessStatus: 'suspended',
        },
      ),
    ).toThrowError(RbacError);
  });
});
