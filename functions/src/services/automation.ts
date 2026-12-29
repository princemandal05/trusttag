import { FieldValue } from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';

import { daysUntil, isExpired } from '../domain/dates.js';
import { SCALING_PROFILES } from '../infra/scaling.js';
import { getDb } from './firebase.js';

export type ReminderBucket = 'd30' | 'd7' | 'd1';

export interface ActiveWarrantyForJob {
  readonly id: string;
  readonly customerUid: string | null;
  readonly brand: string;
  readonly model: string;
  readonly expiresOn: string;
  readonly status: 'active' | 'expired' | 'void';
  readonly remindersSent?: Readonly<Partial<Record<ReminderBucket, boolean>>>;
}

export interface AutomationRepo {
  listActiveWarranties(): Promise<ActiveWarrantyForJob[]>;
  markReminderSent(warrantyId: string, bucket: ReminderBucket): Promise<void>;
  createReminderNotification(params: {
    toUid: string;
    warrantyId: string;
    bucket: ReminderBucket;
    title: string;
    body: string;
  }): Promise<void>;
  markWarrantyExpired(warrantyId: string): Promise<void>;
}

const REMINDER_THRESHOLDS: ReadonlyArray<{ readonly days: number; readonly bucket: ReminderBucket }> = [
  { days: 30, bucket: 'd30' },
  { days: 7, bucket: 'd7' },
  { days: 1, bucket: 'd1' },
];

export function createFirestoreAutomationRepo(): AutomationRepo {
  const db = getDb();

  return {
    async listActiveWarranties() {
      const snap = await db.collection('warranties').where('status', '==', 'active').get();
      return snap.docs.map((doc) => {
        const d = doc.data();
        const snapshot = (d['productSnapshot'] as Record<string, unknown> | undefined) ?? {};
        return {
          id: doc.id,
          customerUid: typeof d['customerUid'] === 'string' ? d['customerUid'] : null,
          brand: String(snapshot['brand'] ?? ''),
          model: String(snapshot['model'] ?? ''),
          expiresOn: String(d['expiresOn'] ?? ''),
          status: 'active' as const,
          remindersSent: (d['remindersSent'] as Partial<Record<ReminderBucket, boolean>>) ?? {},
        };
      });
    },

    async markReminderSent(warrantyId, bucket) {
      await db.collection('warranties').doc(warrantyId).update({
        [`remindersSent.${bucket}`]: true,
        updatedAt: FieldValue.serverTimestamp(),
      });
    },

    async createReminderNotification(params) {
      await db.collection('notifications').add({
        toUid: params.toUid,
        type: 'expiry_reminder',
        title: params.title,
        body: params.body,
        ref: { kind: 'warranty', id: params.warrantyId },
        readAt: null,
        channel: ['in_app', 'push'],
        createdAt: FieldValue.serverTimestamp(),
      });
    },

    async markWarrantyExpired(warrantyId) {
      await db.collection('warranties').doc(warrantyId).update({
        status: 'expired',
        updatedAt: FieldValue.serverTimestamp(),
      });
    },
  };
}

/**
 * Idempotently sends 30-, 7-, and 1-day expiry reminders (IT-AUT-01).
 * Running multiple times on the same day never sends duplicate reminders.
 */
export async function runDailyExpiryReminders(
  repo: AutomationRepo,
  now: Date = new Date(),
): Promise<{ checked: number; sent: number }> {
  const warranties = await repo.listActiveWarranties();
  let sent = 0;

  for (const w of warranties) {
    if (!w.customerUid || !w.expiresOn) continue;
    let remaining: number;
    try {
      remaining = daysUntil(w.expiresOn, now);
    } catch {
      continue;
    }

    const match = REMINDER_THRESHOLDS.find((t) => t.days === remaining);
    if (!match) continue;
    if (w.remindersSent?.[match.bucket]) continue;

    const label = match.days === 1 ? 'tomorrow' : `in ${match.days} days`;
    await repo.createReminderNotification({
      toUid: w.customerUid,
      warrantyId: w.id,
      bucket: match.bucket,
      title: `Warranty expires ${label}`,
      body: `${w.brand} ${w.model} warranty ends on ${w.expiresOn}. Check eligible renewal plans.`,
    });
    await repo.markReminderSent(w.id, match.bucket);
    sent += 1;
  }

  return { checked: warranties.length, sent };
}

/** Marks active warranties past their expiry date (India calendar date) as `expired` (IT-AUT-02). */
export async function runDailyHousekeeping(
  repo: AutomationRepo,
  now: Date = new Date(),
): Promise<{ checked: number; expired: number }> {
  const warranties = await repo.listActiveWarranties();
  let expired = 0;

  for (const w of warranties) {
    if (!w.expiresOn) continue;
    let pastDue = false;
    try {
      pastDue = isExpired(w.expiresOn, now);
    } catch {
      continue;
    }
    if (!pastDue) continue;

    await repo.markWarrantyExpired(w.id);
    expired += 1;
  }

  return { checked: warranties.length, expired };
}

/** Cloud Scheduler v2 trigger: daily 09:00 IST expiry reminders. */
export const dailyExpiryReminders = onSchedule(
  {
    ...SCALING_PROFILES.scheduledJob,
    schedule: '0 9 * * *',
    timeZone: 'Asia/Kolkata',
  },
  async () => {
    await runDailyExpiryReminders(createFirestoreAutomationRepo());
  },
);

/** Cloud Scheduler v2 trigger: daily 01:00 IST housekeeping. */
export const dailyHousekeeping = onSchedule(
  {
    ...SCALING_PROFILES.scheduledJob,
    schedule: '0 1 * * *',
    timeZone: 'Asia/Kolkata',
  },
  async () => {
    await runDailyHousekeeping(createFirestoreAutomationRepo());
  },
);
