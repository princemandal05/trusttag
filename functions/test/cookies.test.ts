import { describe, expect, it } from 'vitest';

import {
  DEFAULT_SESSION_COOKIE_SECONDS,
  MAX_SESSION_COOKIE_SECONDS,
  SESSION_COOKIE_NAME,
  clearSecureCookie,
  clearSessionCookie,
  parseCookieHeader,
  serializeSecureCookie,
  setSessionCookie,
  type CookieResLike,
} from '../src/infra/cookies.js';

function createFakeCookieRes() {
  const headers = new Map<string, string | string[]>();
  const res: CookieResLike = {
    getHeader: (name: string) => headers.get(name.toLowerCase()),
    setHeader: (name: string, value: string | string[]) => {
      headers.set(name.toLowerCase(), value);
    },
  };
  return { res, headers };
}

describe('serializeSecureCookie / clearSecureCookie', () => {
  it('defaults to HttpOnly, Secure, SameSite=Strict, and Path=/', () => {
    const header = serializeSecureCookie(SESSION_COOKIE_NAME, 'tok_abc123', {
      maxAgeSeconds: DEFAULT_SESSION_COOKIE_SECONDS,
    });

    expect(header).toBe(
      `${SESSION_COOKIE_NAME}=tok_abc123; Path=/; SameSite=Strict; Max-Age=${DEFAULT_SESSION_COOKIE_SECONDS}; HttpOnly; Secure`,
    );
  });

  it('enforces __Host- prefix invariants and SameSite=None requires Secure', () => {
    expect(() =>
      serializeSecureCookie(SESSION_COOKIE_NAME, 'tok', { secure: false }),
    ).toThrow(/__Host-.*Secure/i);
    expect(() =>
      serializeSecureCookie(SESSION_COOKIE_NAME, 'tok', { path: '/api' }),
    ).toThrow(/__Host-.*Path/i);
    expect(() =>
      serializeSecureCookie(SESSION_COOKIE_NAME, 'tok', { domain: 'example.com' }),
    ).toThrow(/__Host-.*Domain/i);
    expect(() =>
      serializeSecureCookie('tt_session', 'tok', { sameSite: 'None', secure: false }),
    ).toThrow(/SameSite=None.*Secure/i);
  });

  it('rejects header-splitting characters and out-of-range Max-Age', () => {
    expect(() => serializeSecureCookie('bad name', 'tok')).toThrow(/name/i);
    expect(() => serializeSecureCookie('tt_session', 'abc\r\nInjected: 1')).toThrow(/disallowed/i);
    expect(() => serializeSecureCookie('tt_session', 'abc; Domain=evil.test')).toThrow(
      /disallowed/i,
    );
    expect(() =>
      serializeSecureCookie('tt_session', 'tok', { maxAgeSeconds: MAX_SESSION_COOKIE_SECONDS + 1 }),
    ).toThrow(/maxAgeSeconds/i);
    expect(() => serializeSecureCookie('tt_session', 'tok', { maxAgeSeconds: -1 })).toThrow(
      /maxAgeSeconds/i,
    );
  });

  it('clears cookies immediately with matching security attributes', () => {
    const cleared = clearSecureCookie(SESSION_COOKIE_NAME);
    expect(cleared).toContain(`${SESSION_COOKIE_NAME}=;`);
    expect(cleared).toContain('Max-Age=0');
    expect(cleared).toContain('Expires=Thu, 01 Jan 1970 00:00:00 GMT');
    expect(cleared).toContain('HttpOnly');
    expect(cleared).toContain('Secure');
    expect(cleared).toContain('SameSite=Strict');
  });
});

describe('setSessionCookie / clearSessionCookie / parseCookieHeader', () => {
  it('appends Set-Cookie headers without overwriting existing cookies', () => {
    const { res, headers } = createFakeCookieRes();
    headers.set('set-cookie', 'existing=1; Path=/; HttpOnly; Secure');

    setSessionCookie(res, 'sessionJwtValue');
    clearSessionCookie(res, {}, 'old_session');

    const all = headers.get('set-cookie');
    expect(Array.isArray(all)).toBe(true);
    expect(all).toHaveLength(3);
    expect((all as string[])[1]).toContain(`${SESSION_COOKIE_NAME}=sessionJwtValue`);
    expect((all as string[])[2]).toContain('old_session=;');
  });

  it('parses cookies safely into a Map preserving `=` in values and ignoring bad entries', () => {
    const parsed = parseCookieHeader(
      `__Host-tt_session=abc==; __proto__=ignored; bad=one\r\ntwo; malformed; theme=dark`,
    );

    expect(parsed.get('__Host-tt_session')).toBe('abc==');
    expect(parsed.get('theme')).toBe('dark');
    expect(parsed.has('bad')).toBe(false);
    expect(parsed.has('malformed')).toBe(false);
    expect(Object.prototype.hasOwnProperty.call(Object.prototype, 'polluted')).toBe(false);
  });
});
