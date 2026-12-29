import { getApps, initializeApp, type App } from 'firebase-admin/app';
import { getAuth, type Auth } from 'firebase-admin/auth';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';

function ensureApp(): App {
  const existing = getApps();
  if (existing.length > 0 && existing[0]) {
    return existing[0];
  }
  return initializeApp();
}

/** Lazy Firebase Auth Admin instance (safe to import in unit tests). */
export function getFirebaseAuth(): Auth {
  return getAuth(ensureApp());
}

let dbInstance: Firestore | undefined;

/** Lazy Cloud Firestore Admin instance (safe to import in unit tests). */
export function getDb(): Firestore {
  if (!dbInstance) {
    dbInstance = getFirestore(ensureApp());
    dbInstance.settings({ ignoreUndefinedProperties: true });
  }
  return dbInstance;
}
