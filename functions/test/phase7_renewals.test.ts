import { describe, expect, it, vi } from 'vitest';

import {
  handleListEligiblePlans,
  handlePurchaseRenewal,
  type RenewalRepo,
} from '../src/callable/renewals.js';
import type { AuditWriter } from '../src/services/audit.js';

const planExt12 = {
  id: 'planExt12',
  manufacturerId: 'mfg-aster',
  category: 'washing_machine',
  name: 'Extend 12 Months',
  addMonths: 12,
  pricePaise: 149900,
  windowDaysBeforeExpiry: 30,
  windowDaysAfterExpiry: 60,
  active: true,
};

function createDeps(overrides?: Partial<RenewalRepo>) {
  const audit: AuditWriter = { write: vi.fn(async () => undefined) };
  const repo: RenewalRepo = {
    getWarranty: vi.fn(async () => ({
      id: 'wt-1',
      customerUid: 'cust-1',
      manufacturerId: 'mfg-aster',
      category: 'washing_machine',
      expiresOn: '2027-01-10', // 12 days after 2026-12-29
      status: 'active' as const,
    })),
    listPlansForBrandCategory: vi.fn(async () => [planExt12]),
    getPlan: vi.fn(async () => planExt12),
    findRenewalByRequestId: vi.fn(async () => null),
    executeRenewalTxn: vi.fn(async () => ({ renewalId: 'ren-1' })),
    ...overrides,
  };
  return { repo, audit, now: () => new Date('2026-12-29T06:00:00.000Z') };
}

describe('Phase 7: Renewals & Extensions', () => {
  it('IT-REN-01/03: renews before expiry and replays idempotently on repeated requestId', async () => {
    const deps = createDeps();
    const list = await handleListEligiblePlans(
      { auth: { uid: 'cust-1', token: { role: 'customer' } }, data: { warrantyId: 'wt-1' } },
      deps,
    );
    expect(list.plans).toHaveLength(1);

    const res = await handlePurchaseRenewal(
      {
        auth: { uid: 'cust-1', token: { role: 'customer' } },
        data: { requestId: 'req-renew-001', warrantyId: 'wt-1', planId: 'planExt12', testPaymentToken: 'tok_test' },
      },
      deps,
    );
    expect(res.toExpiresOn).toBe('2028-01-10');

    const replayDeps = createDeps({
      findRenewalByRequestId: vi.fn(async () => ({
        renewalId: 'ren-1',
        toExpiresOn: '2028-01-10',
        receiptPath: 'receipts/cust-1/req-renew-001.pdf',
      })),
    });
    const replay = await handlePurchaseRenewal(
      {
        auth: { uid: 'cust-1', token: { role: 'customer' } },
        data: { requestId: 'req-renew-001', warrantyId: 'wt-1', planId: 'planExt12', testPaymentToken: 'tok_test' },
      },
      replayDeps,
    );
    expect(replay.replayed).toBe(true);
    expect(replayDeps.repo.executeRenewalTxn).not.toHaveBeenCalled();
  });

  it('IT-REN-02: rejects renewal outside eligibility window', async () => {
    const deps = createDeps({
      getWarranty: vi.fn(async () => ({
        id: 'wt-far',
        customerUid: 'cust-1',
        manufacturerId: 'mfg-aster',
        category: 'washing_machine',
        expiresOn: '2027-06-01', // >150 days away
        status: 'active' as const,
      })),
    });

    await expect(
      handlePurchaseRenewal(
        {
          auth: { uid: 'cust-1', token: { role: 'customer' } },
          data: { requestId: 'req-renew-002', warrantyId: 'wt-far', planId: 'planExt12', testPaymentToken: 'tok_test' },
        },
        deps,
      ),
    ).rejects.toMatchObject({ details: { errorCode: 'RENEWAL_NOT_ELIGIBLE' } });
  });
});
