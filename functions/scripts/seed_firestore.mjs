/**
 * Idempotent Firestore seeder loading the self-created TrustTag dataset into
 * your Firebase project (e.g. `trusttag-app`).
 *
 * Usage (PowerShell):
 *   $env:GOOGLE_APPLICATION_CREDENTIALS="C:\keys\trusttag-key.json"
 *   node functions/scripts/seed_firestore.mjs
 */
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');

function loadJson(relPath) {
  return JSON.parse(readFileSync(join(ROOT, 'dataset', relPath), 'utf8'));
}

initializeApp();
const db = getFirestore();
const now = FieldValue.serverTimestamp();

async function upsertBatch(collectionName, items, extraFields = () => ({})) {
  const CHUNK = 400; // Stay safely under Firestore 500-op batch limit.
  for (let i = 0; i < items.length; i += CHUNK) {
    const slice = items.slice(i, i + CHUNK);
    const batch = db.batch();
    for (const item of slice) {
      const { id, ...rest } = item;
      const ref = db.collection(collectionName).doc(id);
      batch.set(ref, { ...rest, ...extraFields(item), updatedAt: now, createdAt: now }, { merge: true });
    }
    await batch.commit();
  }
  console.log(`Seeded ${items.length} docs into ${collectionName}`);
}

const manufacturers = loadJson('catalogue/manufacturers.json');
const products = loadJson('catalogue/products.json');
const policies = loadJson('policies/policies.json');
const plans = loadJson('plans/plans.json');
const retailers = loadJson('records/retailers.json');
const warranties = loadJson('records/warranties.json');

await upsertBatch('manufacturers', manufacturers);
await upsertBatch('retailers', retailers);
await upsertBatch('products', products);
await upsertBatch('policies', policies);
await upsertBatch('plans', plans);

// Seed sample approved authorisations so retailers can issue immediately in testing.
const authDocs = manufacturers.map((mfr, idx) => {
  const ret = retailers[idx % retailers.length];
  return {
    id: `auth-${mfr.id}-${ret.id}`,
    manufacturerId: mfr.id,
    retailerId: ret.id,
    manufacturerName: mfr.brandName,
    retailerName: ret.shopName,
    manufacturerOwnerUid: mfr.ownerUid,
    retailerOwnerUid: ret.ownerUid,
    status: 'approved',
    categories: mfr.categories,
    initiatedBy: 'manufacturer',
  };
});
await upsertBatch('authorisations', authDocs);

// Seed first 25 warranties + serialRegistry entries (keeps Spark free writes light).
const sampleWarranties = warranties.slice(0, 25);
await upsertBatch('warranties', sampleWarranties);

const serialEntries = sampleWarranties
  .filter((w) => w.manufacturerId && w.serialNumber)
  .map((w) => ({
    id: `${w.manufacturerId}__${w.serialNumber}`,
    warrantyId: w.id,
    retailerId: w.retailerId,
  }));
await upsertBatch('serialRegistry', serialEntries);

console.log('Seed complete! Refresh Firebase Console -> Firestore -> Data.');
