/**
 * Manual Spark-friendly runner for TrustTag's scheduled automation workflows
 * (`dailyExpiryReminders` and `dailyHousekeeping`).
 *
 * Usage (PowerShell):
 *   $env:GOOGLE_APPLICATION_CREDENTIALS="C:\keys\trusttag-key.json"
 *   node functions/scripts/run_automation.mjs --dry-run
 *   node functions/scripts/run_automation.mjs --now=2026-12-29
 */
import {
  createFirestoreAutomationRepo,
  runDailyExpiryReminders,
  runDailyHousekeeping,
} from '../lib/services/automation.js';

const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run');
const nowArg = args.find((a) => a.startsWith('--now='))?.slice('--now='.length);
const now = nowArg ? new Date(`${nowArg}T09:00:00+05:30`) : new Date();

if (Number.isNaN(now.getTime())) {
  console.error('Invalid --now value. Use YYYY-MM-DD.');
  process.exit(1);
}

const realRepo = createFirestoreAutomationRepo();

const repo = dryRun
  ? {
      listActiveWarranties: () => realRepo.listActiveWarranties(),
      markReminderSent: async (warrantyId, bucket) => {
        console.log(`[DRY RUN] markReminderSent warranty=${warrantyId} bucket=${bucket}`);
      },
      createReminderNotification: async ({ toUid, warrantyId, bucket, title }) => {
        console.log(`[DRY RUN] notify to=${toUid} warranty=${warrantyId} bucket=${bucket} title="${title}"`);
      },
      markWarrantyExpired: async (warrantyId) => {
        console.log(`[DRY RUN] markWarrantyExpired warranty=${warrantyId}`);
      },
    }
  : realRepo;

const reminders = await runDailyExpiryReminders(repo, now);
const housekeeping = await runDailyHousekeeping(repo, now);

console.log(
  JSON.stringify(
    {
      mode: dryRun ? 'dry-run' : 'live',
      now: now.toISOString(),
      reminders,
      housekeeping,
    },
    null,
    2,
  ),
);
