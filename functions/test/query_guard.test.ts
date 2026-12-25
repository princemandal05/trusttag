import { describe, expect, it } from 'vitest';

import {
  MAX_IN_FILTER_VALUES,
  assertNoInjectionKeys,
  firestoreDocIdSchema,
  parseSafeFilters,
  safeQueryTextSchema,
} from '../src/infra/query_guard.js';

describe('firestoreDocIdSchema', () => {
  it('accepts safe alphanumeric/hyphen/underscore document IDs', () => {
    expect(firestoreDocIdSchema.safeParse('wt-2026_001').success).toBe(true);
    expect(firestoreDocIdSchema.safeParse('brand123').success).toBe(true);
  });

  it('rejects path traversal, slashes, SQL/NoSQL characters, and reserved IDs', () => {
    for (const bad of [
      '',
      '../users/admin',
      'wt/123',
      'wt\\123',
      'wt; DROP TABLE users;--',
      'wt$ne',
      '__name__',
      'id with space',
      'a'.repeat(129),
    ]) {
      expect(firestoreDocIdSchema.safeParse(bad).success, `should reject ${bad}`).toBe(false);
    }
  });
});

describe('safeQueryTextSchema', () => {
  it('preserves legitimate names with apostrophes and rejects control/null bytes', () => {
    const schema = safeQueryTextSchema(60);
    expect(schema.parse("  O'Connor LG TV  ")).toBe("O'Connor LG TV");
    expect(schema.safeParse('query\u0000injection').success).toBe(false);
    expect(schema.safeParse('a'.repeat(61)).success).toBe(false);
  });
});

describe('assertNoInjectionKeys', () => {
  it('allows normal plain objects and arrays', () => {
    expect(() =>
      assertNoInjectionKeys({ status: 'active', tags: ['tv', 'extended'] }),
    ).not.toThrow();
  });

  it('rejects prototype pollution keys, $ operator keys, and deep nesting', () => {
    const protoPayload = JSON.parse('{"__proto__":{"role":"admin"}}') as unknown;
    expect(() => assertNoInjectionKeys(protoPayload)).toThrow(/prototype/i);
    expect(() => assertNoInjectionKeys({ constructor: {} })).toThrow(/prototype/i);
    expect(() => assertNoInjectionKeys({ email: { $ne: null } })).toThrow(/operator/i);
    expect(() =>
      assertNoInjectionKeys({ a: { b: { c: { d: { e: { f: 'too deep' } } } } } }),
    ).toThrow(/depth/i);
  });
});

describe('parseSafeFilters', () => {
  const allowedFields = ['status', 'category', 'manufacturerId'] as const;

  it('accepts valid allowlisted scalar and `in` filters', () => {
    const filters = parseSafeFilters(
      [
        { field: 'status', op: '==', value: 'active' },
        { field: 'category', op: 'in', value: ['tv', 'fridge'] },
      ],
      allowedFields,
    );
    expect(filters).toHaveLength(2);
  });

  it('rejects SQL/NoSQL injection payloads, disallowed fields, and extra properties', () => {
    // Disallowed sensitive field
    expect(() =>
      parseSafeFilters([{ field: 'role', op: '==', value: 'admin' }], allowedFields),
    ).toThrow();

    // Operator object injection instead of scalar value
    expect(() =>
      parseSafeFilters(
        [{ field: 'status', op: '==', value: { $ne: 'revoked' } }],
        allowedFields,
      ),
    ).toThrow(/operator/i);

    // Extra unexpected property (`.strict()`)
    expect(() =>
      parseSafeFilters(
        [{ field: 'status', op: '==', value: 'active', rawSql: 'OR 1=1' }],
        allowedFields,
      ),
    ).toThrow();

    // Operator/value shape mismatch
    expect(() =>
      parseSafeFilters([{ field: 'status', op: 'in', value: 'active' }], allowedFields),
    ).toThrow();
    expect(() =>
      parseSafeFilters([{ field: 'status', op: '==', value: ['active'] }], allowedFields),
    ).toThrow();

    // Oversized `in` list exceeding Firestore limit
    expect(() =>
      parseSafeFilters(
        [
          {
            field: 'category',
            op: 'in',
            value: Array.from({ length: MAX_IN_FILTER_VALUES + 1 }, (_, i) => `c${i}`),
          },
        ],
        allowedFields,
      ),
    ).toThrow();
  });
});
