import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';

import {
  assertStatelessProduction,
  checkStatelessReadiness,
  createStatelessRequestContext,
} from '../src/infra/stateless.js';

function listTsFiles(dir: string): string[] {
  const files: string[] = [];
  for (const entry of readdirSync(dir)) {
    const full = join(dir, entry);
    if (statSync(full).isDirectory()) {
      files.push(...listTsFiles(full));
    } else if (full.endsWith('.ts')) {
      files.push(full);
    }
  }
  return files;
}

describe('stateless architecture guards', () => {
  it('functions/src has no local disk writes, globalThis mutation, or mutable session maps', () => {
    const srcFiles = listTsFiles(join(process.cwd(), 'src'));
    expect(srcFiles.length).toBeGreaterThan(0);

    const violations: string[] = [];
    const bannedPatterns: Array<[string, RegExp]> = [
      ['local file write', /\b(writeFile|writeFileSync|appendFile|appendFileSync|createWriteStream)\b/],
      ['globalThis mutation', /\bglobalThis\s*\[|\bglobalThis\.[A-Za-z_]+\s*=/],
      ['top-level mutable Map', /^(?:export\s+)?(?:const|let|var)\s+\w+[^=]*=\s*new Map\b/m],
    ];

    for (const file of srcFiles) {
      const content = readFileSync(file, 'utf8');
      for (const [label, pattern] of bannedPatterns) {
        if (pattern.test(content)) {
          violations.push(`${file}: ${label}`);
        }
      }
    }

    expect(violations).toEqual([]);
  });

  it('rejects in-memory stores in production runtime while allowing them in dev/test', () => {
    const inMemory = {
      cache: 'memory' as const,
      rateLimiter: 'memory' as const,
      jobQueue: 'memory' as const,
    };
    const durable = {
      cache: 'redis' as const,
      rateLimiter: 'redis' as const,
      jobQueue: 'firestore' as const,
    };

    expect(checkStatelessReadiness(inMemory, { NODE_ENV: 'test' }).ok).toBe(true);
    expect(checkStatelessReadiness(inMemory, { NODE_ENV: 'production' }).violations).toHaveLength(
      3,
    );
    expect(checkStatelessReadiness(inMemory, { K_SERVICE: 'trusttag-api' }).ok).toBe(false);
    expect(() => assertStatelessProduction(inMemory, { NODE_ENV: 'production' })).toThrow(
      /Stateless production check failed/,
    );
    expect(() => assertStatelessProduction(durable, { NODE_ENV: 'production' })).not.toThrow();
  });

  it('creates frozen per-request contexts with validated request IDs', () => {
    const ctx = createStatelessRequestContext({
      requestId: 'req_abc-123',
      auth: { uid: 'cust-1', token: { role: 'customer' } },
      nowMs: 1_700_000_000_000,
    });

    expect(Object.isFrozen(ctx)).toBe(true);
    expect(ctx.requestId).toBe('req_abc-123');
    expect(ctx.auth?.role).toBe('customer');

    const sanitized = createStatelessRequestContext({
      requestId: 'bad id\r\ninjected',
    });
    expect(sanitized.requestId).toMatch(/^[0-9a-f-]{36}$/);
  });
});
