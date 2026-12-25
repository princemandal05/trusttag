import { describe, expect, it } from 'vitest';

import {
  acceptsBrotli,
  compressBrotli,
  decompressBrotli,
  sendJsonWithBrotli,
  type HttpResLike,
} from '../src/infra/compression.js';

function createFakeRes() {
  const headers = new Map<string, string>();
  let statusCode = 200;
  let body: Buffer | string | undefined;
  const res: HttpResLike = {
    status(code: number) {
      statusCode = code;
      return res;
    },
    setHeader(name: string, value: string) {
      headers.set(name.toLowerCase(), value);
    },
    send(payload: Buffer | string) {
      body = payload;
    },
  };
  return {
    res,
    headers,
    getStatus: () => statusCode,
    getBody: () => body,
  };
}

describe('acceptsBrotli', () => {
  it('accepts br when present with positive quality', () => {
    expect(acceptsBrotli('gzip, deflate, br')).toBe(true);
    expect(acceptsBrotli('br;q=0.8, gzip;q=1')).toBe(true);
    expect(acceptsBrotli(['gzip', 'br'])).toBe(true);
  });

  it('rejects missing header, gzip-only, or br;q=0', () => {
    expect(acceptsBrotli(undefined)).toBe(false);
    expect(acceptsBrotli('gzip, deflate')).toBe(false);
    expect(acceptsBrotli('br;q=0, gzip')).toBe(false);
  });
});

describe('compressBrotli / decompressBrotli', () => {
  it('round-trips JSON payload and significantly shrinks repetitive text', async () => {
    const payload = JSON.stringify({
      warranties: Array.from({ length: 40 }, (_, i) => ({
        id: `wt-${i}`,
        brand: 'Aster',
        model: 'AW-7 Washing Machine',
        status: 'active',
      })),
    });

    const compressed = await compressBrotli(payload);
    const restored = (await decompressBrotli(compressed)).toString('utf8');

    expect(compressed.byteLength).toBeLessThan(Buffer.byteLength(payload, 'utf8'));
    expect(restored).toBe(payload);
  });
});

describe('sendJsonWithBrotli', () => {
  const largePayload = {
    items: Array.from({ length: 40 }, (_, i) => ({
      id: `wt-${i}`,
      brand: 'Aster',
      model: 'AW-7 Washing Machine',
      verification: 'brand_verified',
    })),
  };

  it('compresses large responses with Content-Encoding: br when client accepts br', async () => {
    const fake = createFakeRes();
    const stats = await sendJsonWithBrotli(
      { headers: { 'accept-encoding': 'gzip, deflate, br' } },
      fake.res,
      largePayload,
    );

    expect(stats.compressed).toBe(true);
    expect(stats.sentBytes).toBeLessThan(stats.rawBytes);
    expect(fake.getStatus()).toBe(200);
    expect(fake.headers.get('content-encoding')).toBe('br');
    expect(fake.headers.get('vary')).toBe('Accept-Encoding');

    const decoded = (await decompressBrotli(fake.getBody() as Buffer)).toString('utf8');
    expect(JSON.parse(decoded)).toEqual(largePayload);
  });

  it('skips compression for small payloads and clients without br', async () => {
    const small = createFakeRes();
    const smallStats = await sendJsonWithBrotli(
      { headers: { 'accept-encoding': 'br' } },
      small.res,
      { ok: true },
    );
    expect(smallStats.compressed).toBe(false);
    expect(small.headers.get('content-encoding')).toBeUndefined();

    const noBr = createFakeRes();
    const noBrStats = await sendJsonWithBrotli(
      { headers: { 'accept-encoding': 'gzip' } },
      noBr.res,
      largePayload,
    );
    expect(noBrStats.compressed).toBe(false);
    expect(noBr.headers.get('content-encoding')).toBeUndefined();
    expect(noBr.headers.get('vary')).toBe('Accept-Encoding');
  });
});
