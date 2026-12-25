import type { HttpResLike } from './compression.js';

/** Hardened `__Host-`-prefixed session cookie name (no Domain, Path=/, Secure). */
export const SESSION_COOKIE_NAME = '__Host-tt_session';
/** Default session lifetime (5 days in seconds). */
export const DEFAULT_SESSION_COOKIE_SECONDS = 5 * 24 * 60 * 60;
/** Firebase Auth maximum session cookie lifetime (14 days in seconds). */
export const MAX_SESSION_COOKIE_SECONDS = 14 * 24 * 60 * 60;

export type SameSitePolicy = 'Strict' | 'Lax' | 'None';

export interface SecureCookieOptions {
  /** Max lifetime in seconds (0..14 days). Omit for browser-session lifetime. */
  maxAgeSeconds?: number;
  /** Default: `'Strict'` for strong CSRF protection. */
  sameSite?: SameSitePolicy;
  /** Default: `true`. Only set `false` for explicit local `http://127.0.0.1` tests. */
  secure?: boolean;
  /** Default: `true` so client JS cannot read the cookie (mitigates XSS theft). */
  httpOnly?: boolean;
  /** Default: `'/'`. Must stay `'/'` for `__Host-` cookies. */
  path?: string;
  /** Forbidden for `__Host-` cookies (prevents subdomain cookie tossing). */
  domain?: string;
}

const VALID_COOKIE_NAME = /^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$/;

function hasUnsafeCookieChars(value: string): boolean {
  for (let i = 0; i < value.length; i += 1) {
    const code = value.charCodeAt(i);
    // Reject CTLs, whitespace, ';', and '\\' to block HTTP header splitting.
    if (code <= 32 || code === 127 || code === 59 || code === 92) {
      return true;
    }
  }
  return false;
}

/**
 * Serializes a hardened `Set-Cookie` header value.
 * Defaults to `HttpOnly; Secure; SameSite=Strict; Path=/`.
 */
export function serializeSecureCookie(
  name: string,
  value: string,
  options: SecureCookieOptions = {},
): string {
  if (!VALID_COOKIE_NAME.test(name)) {
    throw new Error('Invalid cookie name');
  }
  if (hasUnsafeCookieChars(value)) {
    throw new Error('Cookie value contains disallowed characters');
  }

  const secure = options.secure ?? true;
  const httpOnly = options.httpOnly ?? true;
  const sameSite = options.sameSite ?? 'Strict';
  const path = options.path ?? '/';
  const domain = options.domain;

  if (sameSite === 'None' && !secure) {
    throw new Error('SameSite=None cookies require Secure=true');
  }

  if (name.startsWith('__Host-')) {
    if (!secure) {
      throw new Error('__Host- cookies require Secure=true');
    }
    if (path !== '/') {
      throw new Error('__Host- cookies require Path=/');
    }
    if (domain !== undefined) {
      throw new Error('__Host- cookies must not set a Domain attribute');
    }
  }

  if (domain !== undefined && !/^[A-Za-z0-9.-]+$/.test(domain)) {
    throw new Error('Invalid cookie Domain attribute');
  }
  if (!path.startsWith('/') || hasUnsafeCookieChars(path)) {
    throw new Error('Invalid cookie Path attribute');
  }

  const parts = [`${name}=${value}`, `Path=${path}`, `SameSite=${sameSite}`];

  if (domain !== undefined) {
    parts.push(`Domain=${domain}`);
  }
  if (options.maxAgeSeconds !== undefined) {
    if (
      !Number.isInteger(options.maxAgeSeconds) ||
      options.maxAgeSeconds < 0 ||
      options.maxAgeSeconds > MAX_SESSION_COOKIE_SECONDS
    ) {
      throw new Error(`maxAgeSeconds must be an integer between 0 and ${MAX_SESSION_COOKIE_SECONDS}`);
    }
    parts.push(`Max-Age=${options.maxAgeSeconds}`);
    if (options.maxAgeSeconds === 0) {
      parts.push('Expires=Thu, 01 Jan 1970 00:00:00 GMT');
    }
  }
  if (httpOnly) {
    parts.push('HttpOnly');
  }
  if (secure) {
    parts.push('Secure');
  }

  return parts.join('; ');
}

/** Builds a matching `Set-Cookie` header that expires and clears a cookie immediately. */
export function clearSecureCookie(
  name: string,
  options: Omit<SecureCookieOptions, 'maxAgeSeconds'> = {},
): string {
  return serializeSecureCookie(name, '', { ...options, maxAgeSeconds: 0 });
}

export interface CookieResLike extends Pick<HttpResLike, 'setHeader'> {
  getHeader?(name: string): string | string[] | number | undefined;
}

function appendSetCookie(res: CookieResLike, cookieHeader: string): void {
  const existing = res.getHeader?.('Set-Cookie');
  if (existing === undefined) {
    res.setHeader('Set-Cookie', cookieHeader);
    return;
  }
  const existingList = Array.isArray(existing) ? existing.map(String) : [String(existing)];
  // Express/Node accept string[] at runtime; type-narrow for our minimal HttpResLike interface.
  (res.setHeader as (name: string, value: string | string[]) => unknown)('Set-Cookie', [
    ...existingList,
    cookieHeader,
  ]);
}

/** Sets the hardened TrustTag session cookie on an HTTP response. */
export function setSessionCookie(
  res: CookieResLike,
  sessionToken: string,
  options: SecureCookieOptions = {},
  cookieName: string = SESSION_COOKIE_NAME,
): string {
  if (sessionToken.length === 0) {
    throw new Error('Session token must be non-empty');
  }
  const header = serializeSecureCookie(cookieName, sessionToken, {
    maxAgeSeconds: DEFAULT_SESSION_COOKIE_SECONDS,
    ...options,
  });
  appendSetCookie(res, header);
  return header;
}

/** Clears the hardened TrustTag session cookie on an HTTP response. */
export function clearSessionCookie(
  res: CookieResLike,
  options: Omit<SecureCookieOptions, 'maxAgeSeconds'> = {},
  cookieName: string = SESSION_COOKIE_NAME,
): string {
  const header = clearSecureCookie(cookieName, options);
  appendSetCookie(res, header);
  return header;
}

/**
 * Safely parses an HTTP `Cookie` header into a `Map` (immune to prototype
 * pollution). Preserves `=` characters inside cookie values (e.g. Base64 JWTs).
 */
export function parseCookieHeader(header: string | undefined): Map<string, string> {
  const cookies = new Map<string, string>();
  if (!header) return cookies;

  for (const pair of header.split(';')) {
    const eqIndex = pair.indexOf('=');
    if (eqIndex <= 0) continue;
    const name = pair.slice(0, eqIndex).trim();
    const value = pair.slice(eqIndex + 1).trim();
    if (!VALID_COOKIE_NAME.test(name)) continue;
    if (hasUnsafeCookieChars(value)) continue;
    if (!cookies.has(name)) {
      cookies.set(name, value);
    }
  }
  return cookies;
}
