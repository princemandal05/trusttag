import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';

const ROOT = join(process.cwd(), '..');
const firestoreRules = readFileSync(join(ROOT, 'firestore.rules'), 'utf8');
const storageRules = readFileSync(join(ROOT, 'storage.rules'), 'utf8');

function extractMatchBlock(source: string, matchHeader: string): string {
  const start = source.indexOf(matchHeader);
  expect(start, `Missing block: ${matchHeader}`).toBeGreaterThanOrEqual(0);
  const openBrace = source.indexOf('{', start + matchHeader.length);
  let depth = 0;
  for (let i = openBrace; i < source.length; i += 1) {
    if (source[i] === '{') depth += 1;
    else if (source[i] === '}') {
      depth -= 1;
      if (depth === 0) return source.slice(openBrace, i + 1);
    }
  }
  throw new Error(`Unclosed block: ${matchHeader}`);
}

describe('Firestore security rules contract (docs/06-SECURITY.md)', () => {
  it('denies access by default and reads roles only from Auth custom claims', () => {
    expect(firestoreRules).toContain("rules_version = '2';");
    expect(firestoreRules).toContain('request.auth.token.role == r');
    expect(firestoreRules).not.toMatch(/resource\.data\.role\s*==/);

    const fallback = extractMatchBlock(firestoreRules, 'match /{document=**}');
    expect(fallback).toContain('allow read, write: if false;');
  });

  it('blocks all client writes to every server-owned collection', () => {
    const serverOnlyWriteCollections = [
      'manufacturers',
      'retailers',
      'authorisations',
      'products',
      'policies',
      'plans',
      'warranties',
      'renewals',
      'claims',
      'explanations',
      'workflowRuns',
      'auditLogs',
      'flags',
    ];
    for (const col of serverOnlyWriteCollections) {
      const block = extractMatchBlock(firestoreRules, `match /${col}/{id}`);
      expect(block, `${col} must deny client writes`).toMatch(/allow write:\s*if false;/);
    }
  });

  it('blocks all client reads and writes on internal collections', () => {
    for (const col of ['serialRegistry', 'pendingLinks']) {
      const block = extractMatchBlock(firestoreRules, `match /${col}/{id}`);
      expect(block, `${col} must deny reads and writes`).toMatch(/allow read, write:\s*if false;/);
    }
  });

  it('restricts user and notification updates to exact allowlisted fields', () => {
    const users = extractMatchBlock(firestoreRules, 'match /users/{uid}');
    expect(users).toContain("hasOnly(['displayName', 'fcmTokens'])");
    expect(users).toContain('allow create, delete: if false;');

    const notifications = extractMatchBlock(firestoreRules, 'match /notifications/{id}');
    expect(notifications).toContain("hasOnly(['readAt'])");
    expect(notifications).toContain('allow create, delete: if false;');
  });

  it('restricts auditLogs and flags reads strictly to admin claim', () => {
    const auditLogs = extractMatchBlock(firestoreRules, 'match /auditLogs/{id}');
    const flags = extractMatchBlock(firestoreRules, 'match /flags/{id}');
    expect(auditLogs).toContain('allow read: if isAdmin();');
    expect(flags).toContain('allow read: if isAdmin();');
  });
});

describe('Storage security rules contract (SEC-11/12)', () => {
  it('denies all paths by default and prevents direct client invoice/receipt writes', () => {
    const fallback = extractMatchBlock(storageRules, 'match /{allPaths=**}');
    expect(fallback).toContain('allow read, write: if false;');

    const invoices = extractMatchBlock(storageRules, 'match /invoices/{retailerId}/{warrantyId}/{file}');
    expect(invoices).toContain('allow write: if false;');

    const receipts = extractMatchBlock(storageRules, 'match /receipts/{uid}/{file}');
    expect(receipts).toContain('allow write: if false;');
  });

  it('scopes claim photo uploads to owner UID with 5 MB limit and MIME allowlist', () => {
    const claims = extractMatchBlock(storageRules, 'match /claims/{uid}/{claimId}/{file}');
    expect(claims).toContain('request.auth.uid == uid');
    expect(claims).toContain('request.resource.size < 5 * 1024 * 1024');
    expect(claims).toContain("image/(jpeg|png)|application/pdf");
  });
});
