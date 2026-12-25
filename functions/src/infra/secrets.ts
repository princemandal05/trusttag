import { defineSecret } from 'firebase-functions/params';

/**
 * Centralized registry of server-only secrets managed by Google Cloud Secret
 * Manager / Firebase Functions v2 (`firebase functions:secrets:set <NAME>`).
 *
 * Clients (Flutter Android / Windows / Web) MUST NEVER receive or embed these
 * values. Attach only the specific secrets each Cloud Function needs:
 *
 * ```ts
 * export const askAssistant = onCall(
 *   { secrets: [serverSecrets.geminiApiKey] },
 *   async (request) => { ... },
 * );
 * ```
 */
export const SERVER_SECRET_NAMES = [
  'GEMINI_API_KEY',
  'REDIS_URL',
  'PASSWORD_PEPPER',
] as const;

export type ServerSecretName = (typeof SERVER_SECRET_NAMES)[number];

export interface SecretParamLike {
  value(): string;
}

export const serverSecrets = {
  /** Google Gemini API key — used exclusively from Cloud Functions. */
  geminiApiKey: defineSecret('GEMINI_API_KEY'),
  /** Redis connection URI (`rediss://...` with TLS in production). */
  redisUrl: defineSecret('REDIS_URL'),
  /** Optional Argon2id server-side pepper for custom credentials. */
  passwordPepper: defineSecret('PASSWORD_PEPPER'),
} as const;

const GOOGLE_API_KEY_PATTERN = /\bAIza[0-9A-Za-z_-]{20,}\b/g;
const PROVIDER_API_KEY_PATTERN = /\bsk-[0-9A-Za-z_-]{20,}\b/g;
const REDIS_CREDENTIAL_PATTERN = /(rediss?:\/\/[^:/\s]*:)([^@\s]+)(@)/gi;
const BEARER_TOKEN_PATTERN = /(Bearer\s+)([A-Za-z0-9._~+/-]+=*)/gi;

function readParamSafely(secret: SecretParamLike): string | undefined {
  try {
    const value = secret.value();
    const trimmed = typeof value === 'string' ? value.trim() : '';
    return trimmed.length > 0 ? trimmed : undefined;
  } catch {
    return undefined;
  }
}

/**
 * Reads an optional server secret from an explicit env override (tests/local)
 * or from the bound Firebase `SecretParam`. Returns `undefined` when missing.
 */
export function getOptionalSecret(
  name: ServerSecretName,
  secret: SecretParamLike = getSecretParam(name),
  env?: NodeJS.ProcessEnv,
): string | undefined {
  if (env) {
    const raw = env[name];
    const trimmed = typeof raw === 'string' ? raw.trim() : '';
    return trimmed.length > 0 ? trimmed : undefined;
  }
  return readParamSafely(secret) ?? getOptionalSecret(name, secret, process.env);
}

/**
 * Reads a required server secret or throws an actionable error containing only
 * the secret name (never any secret value).
 */
export function requireSecret(
  name: ServerSecretName,
  secret: SecretParamLike = getSecretParam(name),
  env?: NodeJS.ProcessEnv,
): string {
  const value = getOptionalSecret(name, secret, env);
  if (!value) {
    throw new Error(
      `Missing required server secret "${name}". Set it with: firebase functions:secrets:set ${name}`,
    );
  }
  return value;
}

function getSecretParam(name: ServerSecretName): SecretParamLike {
  switch (name) {
    case 'GEMINI_API_KEY':
      return serverSecrets.geminiApiKey;
    case 'REDIS_URL':
      return serverSecrets.redisUrl;
    case 'PASSWORD_PEPPER':
      return serverSecrets.passwordPepper;
  }
}

/**
 * Scrubs known runtime secrets and common API key / credential patterns from
 * log or error strings so keys are never leaked to Cloud Logging or clients.
 */
export function redactSecrets(
  input: string,
  knownValues: readonly (string | undefined)[] = [],
): string {
  let output = input;

  for (const candidate of knownValues) {
    if (!candidate) continue;
    const trimmed = candidate.trim();
    if (trimmed.length >= 6) {
      output = output.split(trimmed).join('[REDACTED]');
    }
  }

  output = output.replace(GOOGLE_API_KEY_PATTERN, '[REDACTED]');
  output = output.replace(PROVIDER_API_KEY_PATTERN, '[REDACTED]');
  output = output.replace(REDIS_CREDENTIAL_PATTERN, '$1[REDACTED]$3');
  output = output.replace(BEARER_TOKEN_PATTERN, '$1[REDACTED]');

  return output;
}
