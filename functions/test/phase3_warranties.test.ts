import { describe, expect, it, vi } from 'vitest';

import {
  handleAddCustomerWarranty,
  handleGetWarrantyTerms,
  handleIssueWarranty,
  handleListAuthorisedProducts,
  handleVerifyWarranty,
  type Phase3Repo,
  type ProductDoc,
  type WorkflowStepTrace,
} from '../src/callable/warranties.js';
import type { AuditLogInput, AuditWriter } from '../src/services/audit.js';

const fixedNow = () => new Date('2026-12-29T06:00:00.000Z');
const retAuth = { uid: 'ret-u1', token: { role: 'retailer', businessId: 'ret-1' } };
const custAuth = { uid: 'cust-1', token: { role: 'customer' } };

const wmProduct: ProductDoc = {
  id: 'prodWM',
  manufacturerId: 'mfg-aster',
  category: 'washing_machine',
  brand: 'Aster',
  model: 'AW-7',
  defaultWarrantyMonths: 24,
  serialFormat: '^AS-[0-9]{6}$',
  policyId: 'polWM',
  active: true,
};

function createDeps(overrides?: Partial<Phase3Repo>) {
  const logs: AuditLogInput[] = [];
  const runs: Array<{ outcome: string; steps: WorkflowStepTrace[]; failureCode?: string }> = [];
  const flags: Array<{ kind: string; retailerId: string }> = [];
  const notifications: Array<{ toUid: string; refId: string }> = [];

  const audit: AuditWriter = {
    write: vi.fn(async (entry) => {
      logs.push(entry);
    }),
  };

  const repo: Phase3Repo = {
    getBusinessStatus: vi.fn(async () => 'verified' as const),
    getProduct: vi.fn(async () => wmProduct),
    getApprovedAuthorisation: vi.fn(async () => ({
      manufacturerId: 'mfg-aster',
      categories: ['washing_machine'],
      status: 'approved' as const,
    })),
    listApprovedAuthorisationsForRetailer: vi.fn(async () => [
      { manufacturerId: 'mfg-aster', categories: ['washing_machine'], status: 'approved' as const },
    ]),
    listActiveProductsByManufacturer: vi.fn(async () => [
      wmProduct,
      { ...wmProduct, id: 'prodTV', category: 'television', model: 'ATV-43' },
    ]),
    findCustomerUidByPhone: vi.fn(async () => 'cust-1'),
    createIssuedWarrantyTxn: vi.fn(async () => ({ ok: true as const, warrantyId: 'wt-101' })),
    createFlag: vi.fn(async (f) => {
      flags.push({ kind: f.kind, retailerId: f.retailerId });
    }),
    createNotification: vi.fn(async (n) => {
      notifications.push({ toUid: n.toUid, refId: n.refId });
    }),
    saveWorkflowRun: vi.fn(async (r) => {
      runs.push({ outcome: r.outcome, steps: r.steps, failureCode: r.failureCode });
      return 'run-1';
    }),
    createCustomerWarranty: vi.fn(async () => 'wt-cust-1'),
    getWarranty: vi.fn(async () => ({
      id: 'wt-101',
      manufacturerId: 'mfg-aster',
      retailerId: 'ret-1',
      customerUid: 'cust-1',
      brand: 'Aster',
      model: 'AW-7',
      status: 'active' as const,
      expiresOn: '2028-12-29',
      verificationLevel: 'brand_verified' as const,
      qrToken: 'qr_secret_token_1234567890',
      policyId: 'polWM',
      policyVersion: 1,
    })),
    getPolicy: vi.fn(async () => ({
      id: 'polWM',
      title: 'Aster Standard Policy',
      clauses: [{ id: '1.1', heading: 'Coverage', text: 'Covers motor defects.' }],
      claimProcedure: 'Submit invoice photo and serial number.',
    })),
    ...overrides,
  };

  return { repo, audit, now: fixedNow, logs, runs, flags, notifications };
}

describe('Phase 3: issueWarranty (live automation workflow)', () => {
  it('IT-ISS-01: happy path creates brand_verified warranty, workflow trace, notification, and ID-only audit log', async () => {
    const deps = createDeps();
    const res = await handleIssueWarranty(
      {
        auth: retAuth,
        data: {
          customerPhone: '90000 00001',
          productId: 'prodWM',
          serialNumber: ' as-123456 ',
          purchaseOn: '2026-12-29',
        },
      },
      deps,
    );

    expect(res).toEqual({
      warrantyId: 'wt-101',
      expiresOn: '2028-12-29',
      verificationLevel: 'brand_verified',
      runId: 'run-1',
    });
    expect(deps.runs[0]?.outcome).toBe('success');
    expect(deps.runs[0]?.steps.every((s) => s.status === 'ok')).toBe(true);
    expect(deps.notifications).toEqual([{ toUid: 'cust-1', refId: 'wt-101' }]);
    expect(JSON.stringify(deps.logs)).not.toContain('9000000001');
  });

  it('IT-ISS-02/03: rejects unauthorised retailer or wrong category and logs failed workflow run', async () => {
    const deps = createDeps({
      getApprovedAuthorisation: vi.fn(async () => ({
        manufacturerId: 'mfg-aster',
        categories: ['television'],
        status: 'approved' as const,
      })),
    });

    await expect(
      handleIssueWarranty(
        {
          auth: retAuth,
          data: {
            customerPhone: '9000000001',
            productId: 'prodWM',
            serialNumber: 'AS-123456',
            purchaseOn: '2026-12-29',
          },
        },
        deps,
      ),
    ).rejects.toMatchObject({ details: { errorCode: 'RETAILER_NOT_AUTHORISED' } });

    expect(deps.runs[0]?.outcome).toBe('rejected');
    expect(deps.runs[0]?.failureCode).toBe('RETAILER_NOT_AUTHORISED');
  });

  it('IT-ISS-05: rejects duplicate serial and creates duplicate_serial_attempt flag', async () => {
    const deps = createDeps({
      createIssuedWarrantyTxn: vi.fn(async () => ({ ok: false as const, reason: 'duplicate_serial' as const })),
    });

    await expect(
      handleIssueWarranty(
        {
          auth: retAuth,
          data: {
            customerPhone: '9000000001',
            productId: 'prodWM',
            serialNumber: 'AS-123456',
            purchaseOn: '2026-12-29',
          },
        },
        deps,
      ),
    ).rejects.toMatchObject({ details: { errorCode: 'SERIAL_ALREADY_REGISTERED' } });

    expect(deps.flags).toEqual([{ kind: 'duplicate_serial_attempt', retailerId: 'ret-1' }]);
  });

  it('IT-ISS-06/07: rejects bad serial format and future purchase date', async () => {
    const deps = createDeps();

    await expect(
      handleIssueWarranty(
        {
          auth: retAuth,
          data: { customerPhone: '9000000001', productId: 'prodWM', serialNumber: 'XYZ', purchaseOn: '2026-12-29' },
        },
        deps,
      ),
    ).rejects.toMatchObject({ details: { errorCode: 'SERIAL_FORMAT_INVALID' } });

    await expect(
      handleIssueWarranty(
        {
          auth: retAuth,
          data: { customerPhone: '9000000001', productId: 'prodWM', serialNumber: 'AS-123456', purchaseOn: '2026-12-30' },
        },
        deps,
      ),
    ).rejects.toMatchObject({ details: { errorCode: 'PURCHASE_DATE_INVALID' } });
  });
});

describe('Phase 3: Wallet, Public QR Verify, Authorised Products & Terms', () => {
  it('IT-WAL-02: customer upload is always customer_uploaded', async () => {
    const deps = createDeps();
    const res = await handleAddCustomerWarranty(
      {
        auth: custAuth,
        data: {
          brand: 'Aster',
          model: 'AW-7',
          serialNumber: 'as-111222',
          purchaseOn: '2026-01-31',
          warrantyMonths: 1,
        },
      },
      deps,
    );
    expect(res).toEqual({ warrantyId: 'wt-cust-1' });
    expect(deps.repo.createCustomerWarranty).toHaveBeenCalledWith(
      expect.objectContaining({ expiresOn: '2026-02-28' }),
    );
  });

  it('SEC-07 / IT-VER-01/02: public QR returns ONLY safe fields and rejects wrong token', async () => {
    const deps = createDeps();
    const verified = await handleVerifyWarranty(
      { warrantyId: 'wt-101', qrToken: 'qr_secret_token_1234567890' },
      deps,
    );
    expect(Object.keys(verified).sort()).toEqual([
      'brand',
      'expiresOn',
      'model',
      'status',
      'verificationLevel',
    ]);

    await expect(
      handleVerifyWarranty({ warrantyId: 'wt-101', qrToken: 'wrong_token_value_1234567' }, deps),
    ).rejects.toMatchObject({ code: 'permission-denied' });
  });

  it('filters listAuthorisedProducts by approved categories and protects getWarrantyTerms against IDOR', async () => {
    const deps = createDeps();
    const list = await handleListAuthorisedProducts({ auth: retAuth, data: {} }, deps);
    expect(list.products.map((p) => p.id)).toEqual(['prodWM']);

    const terms = await handleGetWarrantyTerms(
      { auth: custAuth, data: { warrantyId: 'wt-101' } },
      deps,
    );
    expect(terms.policyTitle).toBe('Aster Standard Policy');

    await expect(
      handleGetWarrantyTerms(
        { auth: { uid: 'cust-other', token: { role: 'customer' } }, data: { warrantyId: 'wt-101' } },
        deps,
      ),
    ).rejects.toMatchObject({ code: 'permission-denied' });
  });
});
