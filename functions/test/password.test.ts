import { describe, expect, it } from 'vitest';

import {
  ARGON2ID_DEFAULTS,
  MAX_PASSWORD_BYTES,
  MIN_PASSWORD_LENGTH,
  getPepperFromEnv,
  hashPassword,
  needsRehash,
  passwordSchema,
  verifyPassword,
} from '../src/infra/password.js';

describe('hashPassword / verifyPassword (Argon2id)', () => {
  it('produces an OWASP-default Argon2id PHC hash and verifies matching password', async () => {
    const secret = 'Correct-Horse-Battery-99!';
    const hashed = await hashPassword(secret);

    expect(hashed).toMatch(
      /^\$argon2id\$v=19\$m=19456,t=2,p=1\$[A-Za-z0-9+/]+\$[A-Za-z0-9+/]+$/,
    );
    expect(hashed).not.toContain(secret);
    await expect(verifyPassword(secret, hashed)).resolves.toBe(true);
    await expect(verifyPassword('wrong-password', hashed)).resolves.toBe(false);
  });

  it('uses a unique random salt per hash', async () => {
    const password = 'Same-Password-Twice!';
    const first = await hashPassword(password);
    const second = await hashPassword(password);

    expect(first).not.toBe(second);
    await expect(verifyPassword(password, first)).resolves.toBe(true);
    await expect(verifyPassword(password, second)).resolves.toBe(true);
  });

  it('preserves leading and trailing whitespace instead of silently trimming', async () => {
    const hashed = await hashPassword(' spaced passphrase ');

    await expect(verifyPassword(' spaced passphrase ', hashed)).resolves.toBe(true);
    await expect(verifyPassword('spaced passphrase', hashed)).resolves.toBe(false);
  });

  it('supports optional server-side pepper', async () => {
    const password = 'Peppered-Password-42!';
    const pepper = 'test-pepper-value-do-not-use-in-prod';
    const hashed = await hashPassword(password, { pepper });

    await expect(verifyPassword(password, hashed, pepper)).resolves.toBe(true);
    await expect(verifyPassword(password, hashed)).resolves.toBe(false);
    await expect(verifyPassword(password, hashed, 'wrong-pepper')).resolves.toBe(false);
  });

  it('returns false safely for non-Argon2id, malformed, or empty inputs', async () => {
    const argon2iFake = '$argon2i$v=19$m=19456,t=2,p=1$c2FsdHNhbHRzYWx0c2FsdA$abc';
    await expect(verifyPassword('password123', argon2iFake)).resolves.toBe(false);
    await expect(verifyPassword('password123', 'plaintext')).resolves.toBe(false);
    await expect(verifyPassword('password123', '$argon2id$corrupted')).resolves.toBe(false);
    await expect(verifyPassword('', argon2iFake)).resolves.toBe(false);
    await expect(verifyPassword('a'.repeat(MAX_PASSWORD_BYTES + 1), argon2iFake)).resolves.toBe(
      false,
    );
  });

  it('rejects empty or oversized passwords without leaking input in error messages', async () => {
    await expect(hashPassword('')).rejects.toThrow(/non-empty/i);

    const oversized = `SecretToken_${'x'.repeat(MAX_PASSWORD_BYTES)}`;
    await expect(hashPassword(oversized)).rejects.toSatisfy((error: unknown) => {
      return (
        error instanceof Error &&
        error.message.includes(`${MAX_PASSWORD_BYTES}`) &&
        !error.message.includes('SecretToken_')
      );
    });
  });

  it('rejects invalid cost parameters', async () => {
    await expect(hashPassword('valid-password', { memoryCost: 4 })).rejects.toThrow(/memoryCost/);
    await expect(hashPassword('valid-password', { timeCost: 0 })).rejects.toThrow(/timeCost/);
    await expect(hashPassword('valid-password', { parallelism: 0 })).rejects.toThrow(
      /parallelism/,
    );
    await expect(hashPassword('valid-password', { outputLen: 8 })).rejects.toThrow(/outputLen/);
  });
});

describe('needsRehash', () => {
  it('returns false when hash meets current defaults and true when weaker or invalid', async () => {
    const current = await hashPassword('Strong-Passphrase-1!');
    const weaker = await hashPassword('Strong-Passphrase-1!', {
      memoryCost: 8192,
      timeCost: 1,
      parallelism: 1,
    });

    expect(needsRehash(current)).toBe(false);
    expect(needsRehash(weaker)).toBe(true);
    expect(
      needsRehash(current, { memoryCost: ARGON2ID_DEFAULTS.memoryCost * 2 }),
    ).toBe(true);
    expect(needsRehash('$argon2i$v=19$m=19456,t=2,p=1$c2FsdA$aGFzaA')).toBe(true);
    expect(needsRehash('$argon2id$invalid')).toBe(true);
  });
});

describe('passwordSchema & getPepperFromEnv', () => {
  it('enforces minimum character length and maximum UTF-8 byte length', () => {
    expect(passwordSchema.safeParse('a'.repeat(MIN_PASSWORD_LENGTH - 1)).success).toBe(false);
    expect(passwordSchema.safeParse('a'.repeat(MIN_PASSWORD_LENGTH)).success).toBe(true);
    // Multi-byte UTF-8 characters exceed MAX_PASSWORD_BYTES with fewer code units.
    expect(passwordSchema.safeParse('é'.repeat(MAX_PASSWORD_BYTES / 2 + 1)).success).toBe(false);
  });

  it('reads PASSWORD_PEPPER only when non-empty', () => {
    expect(getPepperFromEnv({})).toBeUndefined();
    expect(getPepperFromEnv({ PASSWORD_PEPPER: '   ' })).toBeUndefined();
    expect(getPepperFromEnv({ PASSWORD_PEPPER: 'secret-value' })).toBe('secret-value');
  });
});
