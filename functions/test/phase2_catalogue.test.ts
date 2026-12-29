import { describe, expect, it, vi } from 'vitest';

import {
  handleDecideAuthorisation,
  handleInviteRetailer,
  handleRequestAuthorisation,
  handleUpsertPlan,
  handleUpsertPolicy,
  handleUpsertProduct,
  type AuthorisationRecord,
  type Phase2Repo,
} from '../src/callable/catalogue.js';
import type { AuditLogInput, AuditWriter } from '../src/services/audit.js';

function makeDeps(overrides?: Partial<Phase2Repo>) {
  const logs: AuditLogInput[] = [];
  const audit: AuditWriter = {
    write: vi.fn(async (entry) => {
      logs.push(entry);
    }),
  };
  const repo: Phase2Repo = {
    getBusinessStatus: vi.fn(async () => 'verified' as const),
    getManufacturer: vi.fn(async (id: string) => ({ id, name: 'Aster', ownerUid: 'mfr-u1', status: 'verified' as const })),
    getRetailer: vi.fn(async (id: string) => ({ id, name: 'Metro', ownerUid: 'ret-u1', status: 'verified' as const })),
    findRetailerByContact: vi.fn(async () => ({ id: 'ret-1', name: 'Metro', ownerUid: 'ret-u1', status: 'verified' as const })),
    findActiveAuthorisation: vi.fn(async () => null),
    createAuthorisation: vi.fn(async () => 'auth-1'),
    getAuthorisation: vi.fn(async (): Promise<AuthorisationRecord | null> => ({
      id: 'auth-1',
      manufacturerId: 'mfg-1',
      retailerId: 'ret-1',
      manufacturerOwnerUid: 'mfr-u1',
      retailerOwnerUid: 'ret-u1',
      status: 'requested',
    })),
    updateAuthorisationDecision: vi.fn(async () => undefined),
    upsertProduct: vi.fn(async () => 'prod-1'),
    getProductOwner: vi.fn(async () => 'mfg-1'),
    upsertPolicy: vi.fn(async () => ({ policyId: 'pol-1', version: 2 })),
    upsertPlan: vi.fn(async () => 'plan-1'),
    getPlanOwner: vi.fn(async () => 'mfg-1'),
    ...overrides,
  };
  return { repo, audit, logs };
}

const mfrAuth = { uid: 'mfr-u1', token: { role: 'manufacturer', businessId: 'mfg-1' } };
const retAuth = { uid: 'ret-u1', token: { role: 'retailer', businessId: 'ret-1' } };

describe('Phase 2: Authorisation', () => {
  it('allows verified manufacturer to invite and verified retailer to request authorisation', async () => {
    const deps = makeDeps();
    expect(
      await handleInviteRetailer({ auth: mfrAuth, data: { retailerContact: '9876543210' } }, deps),
    ).toEqual({ authId: 'auth-1' });
    expect(
      await handleRequestAuthorisation({ auth: retAuth, data: { manufacturerId: 'mfg-1' } }, deps),
    ).toEqual({ authId: 'auth-1' });
    expect(deps.logs).toHaveLength(2);
  });

  it('blocks pending manufacturer and prevents cross-brand authorisation decisions (IT-AUTHZ-03)', async () => {
    const pendingDeps = makeDeps({
      getBusinessStatus: vi.fn(async () => 'pending' as const),
    });
    await expect(
      handleInviteRetailer({ auth: mfrAuth, data: { retailerContact: '9876543210' } }, pendingDeps),
    ).rejects.toMatchObject({ code: 'permission-denied' });

    const crossBrandDeps = makeDeps();
    await expect(
      handleDecideAuthorisation(
        {
          auth: { uid: 'other-u', token: { role: 'manufacturer', businessId: 'mfg-other' } },
          data: { authId: 'auth-1', decision: 'approved' },
        },
        crossBrandDeps,
      ),
    ).rejects.toMatchObject({ code: 'permission-denied' });

    expect(
      await handleDecideAuthorisation(
        { auth: mfrAuth, data: { authId: 'auth-1', decision: 'approved' } },
        crossBrandDeps,
      ),
    ).toEqual({ ok: true });
  });
});

describe('Phase 2: Catalogue (Products, Policies, Plans)', () => {
  it('validates product serial regex and blocks cross-brand edits', async () => {
    const deps = makeDeps();
    await expect(
      handleUpsertProduct(
        {
          auth: mfrAuth,
          data: {
            category: 'washing_machine',
            brand: 'Aster',
            model: 'AW-7',
            defaultWarrantyMonths: 24,
            serialFormat: '[unclosed',
          },
        },
        deps,
      ),
    ).rejects.toMatchObject({ code: 'invalid-argument' });

    const ok = await handleUpsertProduct(
      {
        auth: mfrAuth,
        data: {
          category: 'washing_machine',
          brand: 'Aster',
          model: 'AW-7',
          defaultWarrantyMonths: 24,
          serialFormat: '^AS-[0-9]{6}$',
        },
      },
      deps,
    );
    expect(ok).toEqual({ productId: 'prod-1' });

    const otherOwnerDeps = makeDeps({ getProductOwner: vi.fn(async () => 'mfg-other') });
    await expect(
      handleUpsertProduct(
        {
          auth: mfrAuth,
          data: {
            productId: 'prod-9',
            category: 'tv',
            brand: 'Other',
            model: 'X',
            defaultWarrantyMonths: 12,
            serialFormat: '^X-[0-9]+$',
          },
        },
        otherOwnerDeps,
      ),
    ).rejects.toMatchObject({ code: 'permission-denied' });
  });

  it('publishes versioned policies and renewal plans for verified manufacturers only', async () => {
    const deps = makeDeps();
    const policy = await handleUpsertPolicy(
      {
        auth: mfrAuth,
        data: {
          policyId: 'pol-1',
          category: 'washing_machine',
          title: 'Aster Standard Warranty',
          clauses: [{ id: '1.1', heading: 'Coverage', text: 'Covers motor defects for 24 months.' }],
          exclusions: ['2.1'],
          claimProcedure: 'Submit invoice photo and serial number via TrustTag.',
        },
      },
      deps,
    );
    expect(policy).toEqual({ policyId: 'pol-1', version: 2 });

    const plan = await handleUpsertPlan(
      {
        auth: mfrAuth,
        data: {
          category: 'washing_machine',
          name: 'Extend 12 Months',
          addMonths: 12,
          pricePaise: 149900,
          windowDaysBeforeExpiry: 30,
          windowDaysAfterExpiry: 60,
        },
      },
      deps,
    );
    expect(plan).toEqual({ planId: 'plan-1' });

    await expect(
      handleUpsertPlan({ auth: retAuth, data: { category: 'tv', name: 'X', addMonths: 12, pricePaise: 100, windowDaysBeforeExpiry: 10, windowDaysAfterExpiry: 10 } }, deps),
    ).rejects.toMatchObject({ code: 'permission-denied' });
  });
});
