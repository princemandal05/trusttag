import { describe, expect, it } from 'vitest';

import {
  SERVER_SECRET_NAMES,
  getOptionalSecret,
  redactSecrets,
  requireSecret,
  serverSecrets,
  type SecretParamLike,
} from '../src/infra/secrets.js';

function stubSecret(value: string): SecretParamLike {
  return { value: () => value };
}

function throwingSecret(): SecretParamLike {
  return {
    value: () => {
      throw new Error('Secret not bound in this runtime');
    },
  };
}

describe('serverSecrets registry', () => {
  it('defines Firebase SecretParams for all server-only secrets', () => {
    expect(SERVER_SECRET_NAMES).toEqual([
      'GEMINI_API_KEY',
      'REDIS_URL',
      'PASSWORD_PEPPER',
    ]);
    expect(serverSecrets.geminiApiKey.name).toBe('GEMINI_API_KEY');
    expect(serverSecrets.redisUrl.name).toBe('REDIS_URL');
    expect(serverSecrets.passwordPepper.name).toBe('PASSWORD_PEPPER');
  });
});

describe('getOptionalSecret / requireSecret', () => {
  it('returns trimmed env override when env map is provided', () => {
    expect(
      getOptionalSecret('GEMINI_API_KEY', stubSecret('from-param'), {
        GEMINI_API_KEY: '  from-env  ',
      }),
    ).toBe('from-env');
    expect(
      getOptionalSecret('GEMINI_API_KEY', stubSecret('from-param'), {
        GEMINI_API_KEY: '   ',
      }),
    ).toBeUndefined();
  });

  it('reads from SecretParam and safely handles unbound secrets', () => {
    expect(getOptionalSecret('REDIS_URL', stubSecret('rediss://cache.example:6379'))).toBe(
      'rediss://cache.example:6379',
    );
    expect(getOptionalSecret('GEMINI_API_KEY', throwingSecret())).toBeUndefined();
  });

  it('throws actionable error with secret name when required secret is missing', () => {
    expect(() =>
      requireSecret('GEMINI_API_KEY', stubSecret(''), {}),
    ).toThrow(/GEMINI_API_KEY.*firebase functions:secrets:set GEMINI_API_KEY/);

    expect(
      requireSecret('GEMINI_API_KEY', stubSecret('unused'), {
        GEMINI_API_KEY: 'bound-value',
      }),
    ).toBe('bound-value');
  });
});

describe('redactSecrets', () => {
  it('scrubs known secret values and common API key / credential patterns', () => {
    const rawPepper = 'my-super-secret-pepper';
    const input = [
      `key=AIzaSyDummyExampleKeyForTesting123456`,
      `alt=sk-proj1234567890abcdefghijklmnop`,
      `redis=rediss://default:ultraSecretPass@host.upstash.io:6379`,
      `auth=Bearer eyJhbGciOiJIUzI1NiJ9.payload.sig`,
      `pepper=${rawPepper}`,
    ].join(' ');

    const scrubbed = redactSecrets(input, [rawPepper, undefined, 'short']);

    expect(scrubbed).not.toContain('AIzaSyDummyExampleKeyForTesting123456');
    expect(scrubbed).not.toContain('sk-proj1234567890abcdefghijklmnop');
    expect(scrubbed).not.toContain('ultraSecretPass');
    expect(scrubbed).not.toContain('eyJhbGciOiJIUzI1NiJ9.payload.sig');
    expect(scrubbed).not.toContain(rawPepper);
    expect(scrubbed).toContain('rediss://default:[REDACTED]@host.upstash.io:6379');
    expect(scrubbed).toContain('Bearer [REDACTED]');
  });
});
