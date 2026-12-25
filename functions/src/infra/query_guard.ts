import { z } from 'zod';

/** Allowed Firestore comparison operators for allowlisted dynamic filters. */
export const FIRESTORE_FILTER_OPS = [
  '==',
  '!=',
  '<',
  '<=',
  '>',
  '>=',
  'in',
  'array-contains',
] as const;
export type FirestoreFilterOp = (typeof FIRESTORE_FILTER_OPS)[number];

/** Maximum nesting depth allowed in untrusted query payloads. */
export const MAX_QUERY_DEPTH = 5;
/** Maximum Firestore `in` array size (Firestore hard limit). */
export const MAX_IN_FILTER_VALUES = 30;

const RESERVED_KEYS: ReadonlySet<string> = new Set([
  '__proto__',
  'constructor',
  'prototype',
]);

const SAFE_DOC_ID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

/**
 * Validates a Firestore document ID to prevent path-traversal injection
 * (e.g. `../users/admin`, `/`, `\0`, reserved `__.*__` names, or `$` operators).
 */
export const firestoreDocIdSchema = z
  .string()
  .min(1, 'Document ID is required')
  .max(128, 'Document ID is too long')
  .regex(SAFE_DOC_ID_PATTERN, 'Document ID contains disallowed characters')
  .refine((id) => !id.startsWith('__') || !id.endsWith('__'), 'Reserved document ID is not allowed');

function hasDisallowedControlChar(value: string): boolean {
  for (let i = 0; i < value.length; i += 1) {
    const code = value.charCodeAt(i);
    const isAllowedWhitespace = code === 9 || code === 10 || code === 13;
    if (!isAllowedWhitespace && (code < 32 || code === 127)) {
      return true;
    }
  }
  return false;
}

/**
 * Validates plain-text search input without corrupting valid punctuation such
 * as apostrophes in names (`O'Connor`). Blocks null bytes and control chars.
 */
export function safeQueryTextSchema(maxLength = 120) {
  return z
    .string()
    .trim()
    .max(maxLength, `Search query must not exceed ${maxLength} characters`)
    .refine(
      (value) => !hasDisallowedControlChar(value),
      'Search query contains disallowed control characters',
    );
}

/**
 * Recursively rejects prototype-pollution keys (`__proto__`, `constructor`,
 * `prototype`), NoSQL operator keys starting with `$`, and deeply nested objects.
 *
 * Pair this with strict `zod` schemas on every Cloud Function input boundary.
 */
export function assertNoInjectionKeys(
  value: unknown,
  maxDepth: number = MAX_QUERY_DEPTH,
  currentDepth = 0,
): void {
  if (currentDepth > maxDepth) {
    throw new Error('Query payload exceeds maximum nesting depth');
  }
  if (value === null || typeof value !== 'object') {
    return;
  }

  if (Array.isArray(value)) {
    for (const item of value) {
      assertNoInjectionKeys(item, maxDepth, currentDepth + 1);
    }
    return;
  }

  for (const key of Object.getOwnPropertyNames(value)) {
    if (RESERVED_KEYS.has(key)) {
      throw new Error('Disallowed prototype key in query payload');
    }
    if (key.startsWith('$')) {
      throw new Error('Disallowed operator key in query payload');
    }
    assertNoInjectionKeys(
      (value as Record<string, unknown>)[key],
      maxDepth,
      currentDepth + 1,
    );
  }
}

const scalarValueSchema = z.union([z.string().max(256), z.number().finite(), z.boolean()]);

/**
 * Creates a strict allowlisted filter-clause schema for structured Firestore
 * queries (`collection.where(clause.field, clause.op, clause.value)`).
 *
 * Prevents callers from querying arbitrary/sensitive fields (e.g. `phone`,
 * `role`) or supplying object-shaped operator injections (e.g. `{ $ne: null }`).
 */
export function createAllowlistedFilterSchema<TField extends string>(
  allowedFields: readonly [TField, ...TField[]],
  allowedOps: readonly [FirestoreFilterOp, ...FirestoreFilterOp[]] = FIRESTORE_FILTER_OPS,
) {
  const fieldSchema = z.enum(allowedFields);
  const opSchema = z.enum(allowedOps);

  return z
    .object({
      field: fieldSchema,
      op: opSchema,
      value: z.union([
        scalarValueSchema,
        z.array(scalarValueSchema).min(1).max(MAX_IN_FILTER_VALUES),
      ]),
    })
    .strict()
    .superRefine((clause, ctx) => {
      const isArray = Array.isArray(clause.value);
      if (clause.op === 'in' && !isArray) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          message: 'Filter operator "in" requires an array value',
        });
      }
      if (clause.op !== 'in' && isArray) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          message: `Filter operator "${clause.op}" requires a scalar value`,
        });
      }
    });
}

export interface SafeFilterClause<TField extends string = string> {
  field: TField;
  op: FirestoreFilterOp;
  value: string | number | boolean | Array<string | number | boolean>;
}

/**
 * Parses and validates an untrusted filter array against an explicit field/op
 * allowlist, rejecting prototype pollution, `$` operator keys, and extra props.
 */
export function parseSafeFilters<TField extends string>(
  rawFilters: unknown,
  allowedFields: readonly [TField, ...TField[]],
  maxClauses = 5,
  allowedOps: readonly [FirestoreFilterOp, ...FirestoreFilterOp[]] = FIRESTORE_FILTER_OPS,
): SafeFilterClause<TField>[] {
  assertNoInjectionKeys(rawFilters);
  const listSchema = z
    .array(createAllowlistedFilterSchema(allowedFields, allowedOps))
    .max(maxClauses, `At most ${maxClauses} filters are allowed`);
  return listSchema.parse(rawFilters) as SafeFilterClause<TField>[];
}
