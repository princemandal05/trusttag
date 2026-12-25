import { promisify } from 'node:util';
import {
  brotliCompress as brotliCompressCb,
  brotliDecompress as brotliDecompressCb,
  constants as zlibConstants,
} from 'node:zlib';

const brotliCompressAsync = promisify(brotliCompressCb);
const brotliDecompressAsync = promisify(brotliDecompressCb);

/** Skip compression below 1 KB to avoid CPU overhead on tiny JSON responses. */
export const BROTLI_MIN_BYTES = 1024;
/** Quality 4 is the recommended dynamic JSON API balance (fast + strong ratio). */
export const BROTLI_API_QUALITY = 4;

/** Checks whether an HTTP Accept-Encoding header permits Brotli (`br`). */
export function acceptsBrotli(acceptEncoding: string | string[] | undefined): boolean {
  if (!acceptEncoding) return false;
  const header = Array.isArray(acceptEncoding)
    ? acceptEncoding.join(',')
    : acceptEncoding;
  for (const part of header.toLowerCase().split(',')) {
    const [rawEncoding, ...params] = part.trim().split(';');
    if (rawEncoding?.trim() !== 'br') continue;
    const qParam = params.find((p) => p.trim().startsWith('q='));
    if (!qParam) return true;
    const q = Number.parseFloat(qParam.trim().slice(2));
    return Number.isFinite(q) && q > 0;
  }
  return false;
}

/** Compress a UTF-8 string or Buffer with Brotli. */
export async function compressBrotli(
  input: string | Buffer,
  quality: number = BROTLI_API_QUALITY,
): Promise<Buffer> {
  const buf = typeof input === 'string' ? Buffer.from(input, 'utf8') : input;
  return brotliCompressAsync(buf, {
    params: {
      [zlibConstants.BROTLI_PARAM_QUALITY]: quality,
      [zlibConstants.BROTLI_PARAM_MODE]: zlibConstants.BROTLI_MODE_TEXT,
    },
  });
}

/** Decompress a Brotli Buffer back to a Buffer. */
export async function decompressBrotli(input: Buffer): Promise<Buffer> {
  return brotliDecompressAsync(input);
}

export interface HttpReqLike {
  headers: Record<string, string | string[] | undefined>;
}

export interface HttpResLike {
  status(code: number): HttpResLike;
  setHeader(name: string, value: string): unknown;
  send(body: Buffer | string): unknown;
}

/**
 * Send a JSON HTTP response using Brotli compression when supported by the
 * client and payload size >= BROTLI_MIN_BYTES.
 */
export async function sendJsonWithBrotli(
  req: HttpReqLike,
  res: HttpResLike,
  payload: unknown,
  statusCode = 200,
): Promise<{ compressed: boolean; rawBytes: number; sentBytes: number }> {
  const json = JSON.stringify(payload);
  const rawBuffer = Buffer.from(json, 'utf8');

  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Vary', 'Accept-Encoding');

  if (
    rawBuffer.byteLength >= BROTLI_MIN_BYTES &&
    acceptsBrotli(req.headers['accept-encoding'])
  ) {
    const compressed = await compressBrotli(rawBuffer);
    if (compressed.byteLength < rawBuffer.byteLength) {
      res.setHeader('Content-Encoding', 'br');
      res.status(statusCode).send(compressed);
      return {
        compressed: true,
        rawBytes: rawBuffer.byteLength,
        sentBytes: compressed.byteLength,
      };
    }
  }

  res.status(statusCode).send(rawBuffer);
  return {
    compressed: false,
    rawBytes: rawBuffer.byteLength,
    sentBytes: rawBuffer.byteLength,
  };
}
