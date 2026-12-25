import {
  hash,
  parseOptions,
  verify,
  type Algorithm,
  type Options,
  type Version,
} from '@node-rs/argon2';
import { z } from 'zod';

/** Minimum password length enforced by `passwordSchema`. */
export const MIN_PASSWORD_LENGTH = 8;
/** Hard UTF-8 byte cap to prevent memory/CPU DoS on oversized password inputs. */
export const MAX_PASSWORD_BYTES = 1024;

// Numeric constants avoid runtime issues with `declare const enum` under esbuild/Vitest.
const ARGON2ID_ALGORITHM = 2 as Algorithm;
const ARGON2_VERSION_19 = 1 as Version;

export interface Argon2idCostOptions {
  /** Memory cost in KiB (default: 19456 = 19 MiB, OWASP minimum for t=2, p=1). */
  memoryCost: number;
  /** Number of passes / iterations (default: 2). */
  timeCost: number;
  /** Degree of parallelism / threads (default: 1). */
  parallelism: number;
  /** Derived key length in bytes (default: 32). */
  outputLen: number;
}

export interface PasswordHashOptions extends Partial<Argon2idCostOptions> {
  /**
   * Optional server-side pepper read from Firebase secrets (`PASSWORD_PEPPER`).
   * Never hardcode or store alongside the hash.
   */
  pepper?: string;
}

/** OWASP-recommended Argon2id baseline parameters for Cloud Functions. */
export const ARGON2ID_DEFAULTS: Readonly<Argon2idCostOptions> = Object.freeze({
  memoryCost: 19_456,
  timeCost: 2,
  parallelism: 1,
  outputLen: 32,
});

/** Validates a user-chosen password against length and UTF-8 byte limits. */
export const passwordSchema = z
  .string()
  .min(MIN_PASSWORD_LENGTH, `Password must be at least ${MIN_PASSWORD_LENGTH} characters`)
  .refine(
    (value) => Buffer.byteLength(value, 'utf8') <= MAX_PASSWORD_BYTES,
    `Password must not exceed ${MAX_PASSWORD_BYTES} bytes`,
  );

/** Reads the optional `PASSWORD_PEPPER` secret from environment variables. */
export function getPepperFromEnv(env: NodeJS.ProcessEnv = process.env): string | undefined {
  const raw = env['PASSWORD_PEPPER'];
  if (!raw || raw.trim().length === 0) return undefined;
  return raw;
}

function assertHashablePassword(password: string): void {
  if (typeof password !== 'string' || password.length === 0) {
    throw new Error('Password must be a non-empty string');
  }
  if (Buffer.byteLength(password, 'utf8') > MAX_PASSWORD_BYTES) {
    throw new Error(`Password must not exceed ${MAX_PASSWORD_BYTES} bytes`);
  }
}

function buildOptions(options?: PasswordHashOptions): Options {
  const memoryCost = options?.memoryCost ?? ARGON2ID_DEFAULTS.memoryCost;
  const timeCost = options?.timeCost ?? ARGON2ID_DEFAULTS.timeCost;
  const parallelism = options?.parallelism ?? ARGON2ID_DEFAULTS.parallelism;
  const outputLen = options?.outputLen ?? ARGON2ID_DEFAULTS.outputLen;

  if (!Number.isInteger(memoryCost) || memoryCost < 8) {
    throw new Error('memoryCost must be an integer >= 8 KiB');
  }
  if (!Number.isInteger(timeCost) || timeCost < 1) {
    throw new Error('timeCost must be an integer >= 1');
  }
  if (!Number.isInteger(parallelism) || parallelism < 1 || parallelism > 255) {
    throw new Error('parallelism must be an integer between 1 and 255');
  }
  if (!Number.isInteger(outputLen) || outputLen < 16) {
    throw new Error('outputLen must be an integer >= 16 bytes');
  }

  const resolved: Options = {
    algorithm: ARGON2ID_ALGORITHM,
    version: ARGON2_VERSION_19,
    memoryCost,
    timeCost,
    parallelism,
    outputLen,
  };

  if (options?.pepper !== undefined && options.pepper.length > 0) {
    resolved.secret = Buffer.from(options.pepper, 'utf8');
  }

  return resolved;
}

/**
 * Hash a plaintext password with Argon2id (OWASP defaults + random 16-byte salt).
 * Returns a PHC-formatted string safe to store in a server-only credential store.
 * Never trims the password and never logs input values.
 */
export async function hashPassword(
  password: string,
  options?: PasswordHashOptions,
): Promise<string> {
  assertHashablePassword(password);
  const resolved = buildOptions(options);
  return hash(password, resolved);
}

/**
 * Verify a plaintext password against an Argon2id PHC hash string.
 * Comparison is performed in constant time by `@node-rs/argon2`.
 * Returns `false` safely for malformed, non-Argon2id, or oversized inputs.
 */
export async function verifyPassword(
  password: string,
  encodedHash: string,
  pepper?: string,
): Promise<boolean> {
  if (
    typeof password !== 'string' ||
    password.length === 0 ||
    Buffer.byteLength(password, 'utf8') > MAX_PASSWORD_BYTES
  ) {
    return false;
  }
  if (typeof encodedHash !== 'string' || !encodedHash.startsWith('$argon2id$')) {
    return false;
  }

  const verifyOptions: Options | undefined =
    pepper !== undefined && pepper.length > 0
      ? { secret: Buffer.from(pepper, 'utf8') }
      : undefined;

  try {
    return await verify(encodedHash, password, verifyOptions);
  } catch {
    return false;
  }
}

/**
 * Check whether an existing Argon2id hash should be transparently upgraded on
 * the next successful sign-in (e.g., after raising OWASP cost parameters).
 */
export function needsRehash(
  encodedHash: string,
  target: Partial<Argon2idCostOptions> = {},
): boolean {
  if (typeof encodedHash !== 'string' || !encodedHash.startsWith('$argon2id$')) {
    return true;
  }

  const expectedMemory = target.memoryCost ?? ARGON2ID_DEFAULTS.memoryCost;
  const expectedTime = target.timeCost ?? ARGON2ID_DEFAULTS.timeCost;
  const expectedParallelism = target.parallelism ?? ARGON2ID_DEFAULTS.parallelism;
  const expectedOutputLen = target.outputLen ?? ARGON2ID_DEFAULTS.outputLen;

  try {
    const parsed = parseOptions(encodedHash);
    if (parsed.algorithm !== ARGON2ID_ALGORITHM) return true;
    if (parsed.version !== ARGON2_VERSION_19) return true;
    if (parsed.memoryCost < expectedMemory) return true;
    if (parsed.timeCost < expectedTime) return true;
    if (parsed.parallelism < expectedParallelism) return true;
    if (parsed.outputLen < expectedOutputLen) return true;
    return false;
  } catch {
    return true;
  }
}
