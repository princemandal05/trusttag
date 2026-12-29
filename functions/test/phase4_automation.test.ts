import { describe, expect, it, vi } from 'vitest';

import {
  runDailyExpiryReminders,
  runDailyHousekeeping,
  type AutomationRepo,
} from '../src/services/automation.js';

describe('Phase 4: dailyExpiryReminders & dailyHousekeeping', () => {
  it('IT-AUT-01: sends exactly one reminder at 30 days and skips duplicates on re-run', async () => {
    const sent: Array<{ warrantyId: string; bucket: string }> = [];
    const items: Array<{
      id: string;
      customerUid: string | null;
      brand: string;
      model: string;
      expiresOn: string;
      status: 'active' | 'expired' | 'void';
      remindersSent: Partial<Record<'d30' | 'd7' | 'd1', boolean>>;
    }> = [
      {
        id: 'w-30',
        customerUid: 'cust-1',
        brand: 'Aster',
        model: 'AW-7',
        expiresOn: '2027-01-28', // 30 days after 2026-12-29
        status: 'active',
        remindersSent: {},
      },
      {
        id: 'w-already',
        customerUid: 'cust-1',
        brand: 'Aster',
        model: 'TV-43',
        expiresOn: '2027-01-05', // 7 days after 2026-12-29
        status: 'active',
        remindersSent: { d7: true },
      },
    ];

    const repo: AutomationRepo = {
      listActiveWarranties: vi.fn(async () => items),
      createReminderNotification: vi.fn(async (n) => {
        sent.push({ warrantyId: n.warrantyId, bucket: n.bucket });
      }),
      markReminderSent: vi.fn(async (id, bucket) => {
        const w = items.find((x) => x.id === id);
        if (w) w.remindersSent = { ...w.remindersSent, [bucket]: true };
      }),
      markWarrantyExpired: vi.fn(async () => undefined),
    };

    const now = new Date('2026-12-29T03:30:00.000Z'); // 2026-12-29 IST
    const first = await runDailyExpiryReminders(repo, now);
    const second = await runDailyExpiryReminders(repo, now);

    expect(first).toEqual({ checked: 2, sent: 1 });
    expect(second).toEqual({ checked: 2, sent: 0 });
    expect(sent).toEqual([{ warrantyId: 'w-30', bucket: 'd30' }]);
  });

  it('IT-AUT-02: marks past-expiry active warranties as expired', async () => {
    const expiredIds: string[] = [];
    const repo: AutomationRepo = {
      listActiveWarranties: vi.fn(async () => [
        { id: 'w-old', customerUid: 'c1', brand: 'A', model: 'M', expiresOn: '2026-12-28', status: 'active' as const },
        { id: 'w-today', customerUid: 'c1', brand: 'A', model: 'M', expiresOn: '2026-12-29', status: 'active' as const },
      ]),
      createReminderNotification: vi.fn(async () => undefined),
      markReminderSent: vi.fn(async () => undefined),
      markWarrantyExpired: vi.fn(async (id) => {
        expiredIds.push(id);
      }),
    };

    const result = await runDailyHousekeeping(repo, new Date('2026-12-29T18:00:00.000Z')); // still 29th IST
    expect(result).toEqual({ checked: 2, expired: 1 });
    expect(expiredIds).toEqual(['w-old']);
  });
});
