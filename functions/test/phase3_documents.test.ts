import { describe, expect, it, vi } from 'vitest';

import {
  MAX_UPLOAD_BYTES,
  handleGetDocumentUrl,
  handleGetUploadUrl,
  type DocumentRepo,
} from '../src/callable/documents.js';
import type { AuditWriter } from '../src/services/audit.js';

function createDeps(overrides?: Partial<DocumentRepo>) {
  const audit: AuditWriter = { write: vi.fn(async () => undefined) };
  const repo: DocumentRepo = {
    getBusinessStatus: vi.fn(async () => 'verified' as const),
    getWarrantyAccess: vi.fn(async () => ({
      customerUid: 'cust-1',
      retailerId: 'ret-1',
      invoicePath: 'invoices/ret-1/wt-1/doc.pdf',
    })),
    getRenewalAccess: vi.fn(async () => ({
      customerUid: 'cust-1',
      receiptPath: 'receipts/cust-1/ren-1.pdf',
    })),
    createSignedUploadUrl: vi.fn(async (path) => `https://signed.example/put/${path}`),
    createSignedReadUrl: vi.fn(async (path) => `https://signed.example/get/${path}`),
    ...overrides,
  };
  return { repo, audit, nowMs: () => 1_700_000_000_000 };
}

describe('Phase 3: Document Upload & Read URLs (SEC-11/12)', () => {
  it('issues owner-scoped random UUID paths and rejects .exe or oversized files', async () => {
    const deps = createDeps();

    const invoice = await handleGetUploadUrl(
      {
        auth: { uid: 'ret-u1', token: { role: 'retailer', businessId: 'ret-1' } },
        data: { purpose: 'invoice', warrantyId: 'wt-1', contentType: 'application/pdf', sizeBytes: 1024 },
      },
      deps,
    );
    expect(invoice.path).toMatch(/^invoices\/ret-1\/wt-1\/[0-9a-f-]{36}\.pdf$/);

    const photo = await handleGetUploadUrl(
      {
        auth: { uid: 'cust-1', token: { role: 'customer' } },
        data: { purpose: 'claim_photo', warrantyId: 'wt-1', contentType: 'image/jpeg', sizeBytes: 2048 },
      },
      deps,
    );
    expect(photo.path).toMatch(/^claims\/cust-1\/wt-1\/[0-9a-f-]{36}\.jpg$/);

    // Reject disallowed MIME type (.exe)
    await expect(
      handleGetUploadUrl(
        {
          auth: { uid: 'cust-1', token: { role: 'customer' } },
          data: { purpose: 'claim_photo', contentType: 'application/x-msdownload', sizeBytes: 100 },
        },
        deps,
      ),
    ).rejects.toMatchObject({ code: 'invalid-argument' });

    // Reject >5 MB file
    await expect(
      handleGetUploadUrl(
        {
          auth: { uid: 'cust-1', token: { role: 'customer' } },
          data: { purpose: 'claim_photo', contentType: 'image/png', sizeBytes: MAX_UPLOAD_BYTES + 1 },
        },
        deps,
      ),
    ).rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it('enforces ownership/IDOR on getDocumentUrl for invoices and receipts', async () => {
    const deps = createDeps();

    const ownerUrl = await handleGetDocumentUrl(
      {
        auth: { uid: 'cust-1', token: { role: 'customer' } },
        data: { kind: 'invoice', warrantyId: 'wt-1' },
      },
      deps,
    );
    expect(ownerUrl.url).toContain('invoices/ret-1/wt-1/doc.pdf');

    await expect(
      handleGetDocumentUrl(
        {
          auth: { uid: 'cust-other', token: { role: 'customer' } },
          data: { kind: 'invoice', warrantyId: 'wt-1' },
        },
        deps,
      ),
    ).rejects.toMatchObject({ code: 'permission-denied' });

    await expect(
      handleGetDocumentUrl(
        {
          auth: { uid: 'cust-other', token: { role: 'customer' } },
          data: { kind: 'receipt', renewalId: 'ren-1' },
        },
        deps,
      ),
    ).rejects.toMatchObject({ code: 'permission-denied' });
  });
});
