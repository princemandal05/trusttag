import { describe, expect, it, vi } from 'vitest';

import {
  handleDeleteMyData,
  handleExportMyData,
  type PrivacyRepo,
} from '../src/callable/privacy.js';
import type { AuditLogInput, AuditWriter } from '../src/services/audit.js';

describe('Phase 8: Privacy / DPDP Export & Deletion', () => {
  it('IT-PRV-01/02: exports own bundle, requires confirm:true to delete, and writes ID-only audit log', async () => {
    const logs: AuditLogInput[] = [];
    const audit: AuditWriter = {
      write: vi.fn(async (entry) => {
        logs.push(entry);
      }),
    };
    const repo: PrivacyRepo = {
      exportCustomerData: vi.fn(async () => ({
        exportedAt: '2026-12-29T00:00:00.000Z',
        profile: { role: 'customer' },
        warranties: [{ id: 'wt-1' }],
        renewals: [],
        claims: [],
        notifications: [],
        explanations: [],
      })),
      deleteAndAnonymiseCustomer: vi.fn(async () => ({ warrantiesAnonymised: 1 })),
    };

    const exported = await handleExportMyData(
      { auth: { uid: 'cust-1', token: { role: 'customer' } }, data: {} },
      { repo, audit },
    );
    expect(exported.data.warranties).toHaveLength(1);

    await expect(
      handleDeleteMyData(
        { auth: { uid: 'cust-1', token: { role: 'customer' } }, data: { confirm: false } },
        { repo, audit },
      ),
    ).rejects.toMatchObject({ code: 'invalid-argument' });

    const deleted = await handleDeleteMyData(
      { auth: { uid: 'cust-1', token: { role: 'customer' } }, data: { confirm: true } },
      { repo, audit },
    );
    expect(deleted).toEqual({ ok: true, warrantiesAnonymised: 1 });
    expect(logs.map((l) => l.action)).toEqual(['data_exported', 'data_deleted']);
  });
});
