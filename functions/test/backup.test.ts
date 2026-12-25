import { describe, expect, it } from 'vitest';

import {
  BACKUP_COLLECTIONS,
  buildBackupOutputUri,
  buildFirestoreExportRequest,
  findExpiredBackups,
} from '../src/infra/backup.js';

describe('buildBackupOutputUri / buildFirestoreExportRequest', () => {
  it('builds deterministic UTC date-partitioned GCS export URIs and Firestore request payload', () => {
    const fixedDate = new Date('2026-12-25T02:05:09.000Z');
    const uri = buildBackupOutputUri('trusttag-backups-prod', fixedDate);
    expect(uri).toBe(
      'gs://trusttag-backups-prod/backups/firestore/2026/12/25/export-20261225T020509Z',
    );

    const request = buildFirestoreExportRequest(
      {
        projectId: 'trusttag-prod',
        bucket: 'trusttag-backups-prod',
      },
      fixedDate,
    );
    expect(request.name).toBe('projects/trusttag-prod/databases/(default)');
    expect(request.outputUriPrefix).toBe(uri);
    expect(request.collectionIds).toEqual([...BACKUP_COLLECTIONS]);
  });

  it('rejects invalid bucket names, project IDs, and path-traversal prefixes', () => {
    const date = new Date('2026-12-25T00:00:00.000Z');
    expect(() => buildBackupOutputUri('INVALID_BUCKET', date)).toThrow(/bucket/i);
    expect(() => buildBackupOutputUri('trusttag-backups', date, '../evil')).toThrow(/prefix/i);
    expect(() =>
      buildFirestoreExportRequest({
        projectId: 'BAD PROJECT',
        bucket: 'trusttag-backups',
      }),
    ).toThrow();
  });
});

describe('findExpiredBackups', () => {
  const dayMs = 24 * 60 * 60 * 1000;
  const nowMs = Date.parse('2026-12-25T00:00:00.000Z');

  it('returns only backups older than retentionDays while keeping newest minKeepCount', () => {
    const entries = [
      { prefix: 'd1', createdAtMs: nowMs - 45 * dayMs },
      { prefix: 'd2', createdAtMs: nowMs - 40 * dayMs },
      { prefix: 'd3', createdAtMs: nowMs - 35 * dayMs },
      { prefix: 'd4', createdAtMs: nowMs - 20 * dayMs },
      { prefix: 'd5', createdAtMs: nowMs - 5 * dayMs },
    ];

    const expired = findExpiredBackups(entries, 30, nowMs, 3);
    // d5, d4, d3 are the newest 3 -> ALWAYS kept even though d3 is 35 days old
    expect(expired.map((e) => e.prefix)).toEqual(['d2', 'd1']);
  });

  it('never deletes everything when all backups are older than retentionDays', () => {
    const oldOnly = [
      { prefix: 'old-1', createdAtMs: nowMs - 100 * dayMs },
      { prefix: 'old-2', createdAtMs: nowMs - 90 * dayMs },
      { prefix: 'old-3', createdAtMs: nowMs - 80 * dayMs },
    ];
    expect(findExpiredBackups(oldOnly, 30, nowMs, 3)).toEqual([]);
  });

  it('rejects non-positive retentionDays or minKeepCount', () => {
    expect(() => findExpiredBackups([], 0, nowMs)).toThrow(/retentionDays/i);
    expect(() => findExpiredBackups([], 30, nowMs, 0)).toThrow(/minKeepCount/i);
  });
});
