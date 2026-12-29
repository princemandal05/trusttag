import { afterEach, describe, expect, it } from 'vitest';

import { createTrustTagHttpServer } from '../src/server.js';

describe('standalone HTTP API server (Spark-compatible)', () => {
  let server: ReturnType<typeof createTrustTagHttpServer> | undefined;

  afterEach(async () => {
    if (server) {
      await new Promise<void>((resolve) => server?.close(() => resolve()));
      server = undefined;
    }
  });

  async function startTestServer() {
    server = createTrustTagHttpServer({
      authVerifier: {
        async verifyIdToken(token: string) {
          if (token === 'valid-admin') {
            return { uid: 'adm-1', role: 'admin' };
          }
          throw new Error('bad token');
        },
      },
      handlers: {
        linkPendingWarranties: async ({ auth }) => ({ uid: auth.uid, linkedCount: 3 }),
      },
    });

    await new Promise<void>((resolve) => server?.listen(0, '127.0.0.1', resolve));
    const addr = server.address();
    if (!addr || typeof addr === 'string') throw new Error('expected TCP port');
    return `http://127.0.0.1:${addr.port}`;
  }

  it('serves /healthz, blocks missing auth with 401, returns 404 on unknown endpoint, and invokes handler', async () => {
    const baseUrl = await startTestServer();

    const health = await fetch(`${baseUrl}/healthz`);
    expect(health.status).toBe(200);
    expect((await health.json()) as { status: string }).toMatchObject({ status: 'ok' });

    const missingAuth = await fetch(`${baseUrl}/api/linkPendingWarranties`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: '{}',
    });
    expect(missingAuth.status).toBe(401);

    const unknown = await fetch(`${baseUrl}/api/nope`, {
      method: 'POST',
      headers: { authorization: 'Bearer valid-admin' },
      body: '{}',
    });
    expect(unknown.status).toBe(404);

    const ok = await fetch(`${baseUrl}/api/linkPendingWarranties`, {
      method: 'POST',
      headers: {
        authorization: 'Bearer valid-admin',
        'content-type': 'application/json',
      },
      body: '{}',
    });
    expect(ok.status).toBe(200);
    expect(await ok.json()).toEqual({ result: { uid: 'adm-1', linkedCount: 3 } });
  });
});
