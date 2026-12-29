/**
 * One-off operator script (never bundled in app) to grant the `admin`
 * Firebase Auth custom claim to an existing account.
 *
 * Usage (PowerShell):
 *   $env:GOOGLE_APPLICATION_CREDENTIALS="C:\keys\trusttag-key.json"
 *   node functions/scripts/grant_admin.mjs --email your-admin@example.com
 */
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';

function readArg(flag) {
  const idx = process.argv.indexOf(flag);
  if (idx === -1) return undefined;
  return process.argv[idx + 1]?.trim();
}

const email = readArg('--email');
const uidArg = readArg('--uid');

if (!email && !uidArg) {
  console.error('Provide --email <address> or --uid <uid>');
  process.exit(1);
}

initializeApp();
const auth = getAuth();
const db = getFirestore();

const user = uidArg ? await auth.getUser(uidArg) : await auth.getUserByEmail(email);
await auth.setCustomUserClaims(user.uid, { role: 'admin' });

const now = FieldValue.serverTimestamp();
await db.collection('users').doc(user.uid).set(
  {
    role: 'admin',
    status: 'verified',
    updatedAt: now,
  },
  { merge: true },
);

await db.collection('auditLogs').add({
  actorUid: 'system-operator',
  actorRole: 'system',
  action: 'admin_role_granted',
  subjectType: 'user',
  subjectId: user.uid,
  at: now,
  meta: { method: 'grant_admin_script' },
});

console.log(`Granted admin custom claim to uid=${user.uid}. Sign out and back in to refresh token.`);
