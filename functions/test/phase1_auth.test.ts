import { describe, expect, it, vi } from 'vitest';

import {
  handleAdminDecideBusiness,
  handleLinkPendingWarranties,
  handleRegisterBusiness,
  type BusinessRecord,
  type Phase1AuthRepo,
} from '../src/callable/auth.js';
import type { AuditLogInput, AuditWriter } from '../src/services/audit.js';

function createFakeDeps(initial?: { existing?: BusinessRecord | null; byId?: BusinessRecord | null; linkedCount?: number }) {
  const auditLogs: AuditLogInput[] = [];
  const audit: AuditWriter = {
    write: vi.fn(async (entry: AuditLogInput) => {
      auditLogs.push(entry);
    }),
  };
  const repo: Phase1AuthRepo = {
    findBusinessByOwner: vi.fn(async () => initial?.existing ?? null),
    createPendingBusiness: vi.fn(async () => 'biz-101'),
    getBusinessById: vi.fn(async () => initial?.byId ?? null),
    updateBusinessDecision: vi.fn(async () => undefined),
    setUserCustomClaims: vi.fn(async () => undefined),
    linkPendingByPhone: vi.fn(async () => initial?.linkedCount ?? 0),
  };
  return { repo, audit, auditLogs };
}

describe('Phase 1: registerBusiness', () => {
  it('registers a pending retailer with normalised phone and writes ID-only audit log', async () => {
    const deps = createFakeDeps();
    const res = await handleRegisterBusiness(
      {
        auth: { uid: 'ret-owner-1', token: {} },
        data: {
          kind: 'retailer',
          name: 'Metro Electronics',
          city: 'Pune',
          contact: '98765 43210',
        },
      },
      deps,
    );

    expect(res).toEqual({ businessId: 'biz-101', status: 'pending' });
    expect(deps.repo.createPendingBusiness).toHaveBeenCalledWith({
      kind: 'retailer',
      ownerUid: 'ret-owner-1',
      name: 'Metro Electronics',
      city: 'Pune',
      contact: '+919876543210',
    });
    expect(deps.auditLogs).toHaveLength(1);
    expect(JSON.stringify(deps.auditLogs)).not.toContain('9876543210');
  });

  it('rejects duplicate registration, unauthenticated calls, and invalid contact', async () => {
    const unauthDeps = createFakeDeps();
    await expect(
      handleRegisterBusiness({ auth: null, data: {} }, unauthDeps),
    ).rejects.toMatchObject({ code: 'unauthenticated' });

    const dupDeps = createFakeDeps({
      existing: { id: 'b-1', kind: 'retailer', ownerUid: 'u1', status: 'pending' },
    });
    await expect(
      handleRegisterBusiness(
        {
          auth: { uid: 'u1', token: {} },
          data: { kind: 'retailer', name: 'Shop', contact: '9876543210' },
        },
        dupDeps,
      ),
    ).rejects.toMatchObject({ code: 'already-exists' });

    const badEmailDeps = createFakeDeps();
    await expect(
      handleRegisterBusiness(
        {
          auth: { uid: 'm1', token: {} },
          data: { kind: 'manufacturer', name: 'Aster', contact: 'not-an-email' },
        },
        badEmailDeps,
      ),
    ).rejects.toMatchObject({ code: 'invalid-argument' });
  });
});

describe('Phase 1: adminDecideBusiness', () => {
  it('allows admin to verify a business and sets role + businessId custom claims', async () => {
    const deps = createFakeDeps({
      byId: { id: 'biz-101', kind: 'manufacturer', ownerUid: 'mfr-owner-1', status: 'pending' },
    });
    const res = await handleAdminDecideBusiness(
      {
        auth: { uid: 'adm-1', token: { role: 'admin' } },
        data: { businessId: 'biz-101', kind: 'manufacturer', decision: 'verified' },
      },
      deps,
    );

    expect(res).toEqual({ ok: true });
    expect(deps.repo.setUserCustomClaims).toHaveBeenCalledWith('mfr-owner-1', {
      role: 'manufacturer',
      businessId: 'biz-101',
    });
    expect(deps.auditLogs[0]?.action).toBe('business_verified');
  });

  it('clears businessId claim when suspending and rejects non-admin callers', async () => {
    const deps = createFakeDeps({
      byId: { id: 'biz-101', kind: 'retailer', ownerUid: 'ret-1', status: 'verified' },
    });
    await handleAdminDecideBusiness(
      {
        auth: { uid: 'adm-1', token: { role: 'admin' } },
        data: { businessId: 'biz-101', kind: 'retailer', decision: 'suspended' },
      },
      deps,
    );
    expect(deps.repo.setUserCustomClaims).toHaveBeenCalledWith('ret-1', { role: 'retailer' });

    await expect(
      handleAdminDecideBusiness(
        {
          auth: { uid: 'cust-1', token: { role: 'customer' } },
          data: { businessId: 'biz-101', kind: 'retailer', decision: 'verified' },
        },
        deps,
      ),
    ).rejects.toMatchObject({ code: 'permission-denied' });
  });
});

describe('Phase 1: linkPendingWarranties', () => {
  it('links pending warranties using verified Auth phone claim only', async () => {
    const deps = createFakeDeps({ linkedCount: 2 });
    const res = await handleLinkPendingWarranties(
      {
        auth: { uid: 'cust-1', token: { role: 'customer', phone_number: '+919000000001' } },
        data: {},
      },
      deps,
    );

    expect(res).toEqual({ linkedCount: 2 });
    expect(deps.repo.linkPendingByPhone).toHaveBeenCalledWith('+919000000001', 'cust-1');
    expect(deps.auditLogs[0]?.meta).toEqual({ linkedCount: 2 });
  });

  it('returns 0 when phone_number claim missing and denies non-customers', async () => {
    const deps = createFakeDeps({ linkedCount: 5 });
    const res = await handleLinkPendingWarranties(
      { auth: { uid: 'cust-1', token: { role: 'customer' } }, data: {} },
      deps,
    );
    expect(res).toEqual({ linkedCount: 0 });

    await expect(
      handleLinkPendingWarranties(
        { auth: { uid: 'ret-1', token: { role: 'retailer' } }, data: {} },
        deps,
      ),
    ).rejects.toMatchObject({ code: 'permission-denied' });
  });
});
