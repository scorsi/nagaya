import { test as base, expect, type CDPSession } from '@playwright/test';
import { execFileSync, spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { createServer } from 'node:https';
import { createServer as createPortServer } from 'node:net';
import { tmpdir } from 'node:os';
import { resolve, join } from 'node:path';

const authenticatorOptions = { protocol: 'ctap2' as const, transport: 'internal' as const, hasResidentKey: true, hasUserVerification: true, isUserVerified: true, automaticPresenceSimulation: true };
interface AppFixture {
  origin: string;
  enroll: () => string;
  state: () => Promise<{ credentials: { id: string; name: string }[]; sessions: Record<string, number> }>;
  register: (name?: string) => Promise<void>;
  storeRequests: () => number;
  cdp: CDPSession;
  authenticatorId: string;
  authenticatorOptions: typeof authenticatorOptions;
}

// Each behavior gets a new server, private state and real virtual-authenticator enrollment.
export const test = base.extend<{ app: AppFixture }>({
  app: async ({ page }, use, info) => {
    const appDirectory = resolve(import.meta.dirname, '..');
    const temporary = await mkdtemp(join(tmpdir(), 'yagura-e2e-'));
    const appPort = createPortServer();
    await new Promise<void>(done => appPort.listen(0, '127.0.0.1', done));
    const port = (appPort.address() as { port: number }).port;
    await new Promise<void>(done => appPort.close(() => done()));
    const origin = `http://localhost:${port}`;
    execFileSync('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1', '-keyout', join(temporary, 'key.pem'), '-out', join(temporary, 'cert.pem'), '-subj', '/CN=localhost', '-addext', 'subjectAltName=DNS:localhost'], { stdio: 'ignore' });
    await writeFile(join(temporary, 'reader'), 'e2e-reader-token\n', { mode: 0o600 });
    const now = BigInt(Date.now()) * 1_000_000n;
    const stream = (node: string, ns: bigint) => ({ node, streamId: Buffer.alloc(16, node === 'fresh' ? 1 : 2).toString('base64'), ackedSeq: '42', lastReceiveNs: ns.toString(), lastRecordNs: ns.toString() });
    const payload = {
      streams: [
        { ...stream('fresh', now - 1_200_000_000_000n), streamId: Buffer.alloc(16, 3).toString('base64'), ackedSeq: '7' },
        stream('fresh', now), stream('silent', now - 1_200_000_000_000n)
      ],
      agents: { fresh: { version: 'e2e', spoolBytes: '1024', spoolLimitBytes: '4096', paused: true, oldestUnackedNs: now.toString() } },
      diskFreeBytes: '123456', diskReserveBytes: '2048'
    };
    let storeRequests = 0;
    const store = createServer({ key: await readFile(join(temporary, 'key.pem')), cert: await readFile(join(temporary, 'cert.pem')) }, (request, response) => {
      if (request.url !== '/v1/status' || request.headers.authorization !== 'Bearer e2e-reader-token') {
        response.writeHead(401); response.end(); return;
      }
      storeRequests++;
      response.writeHead(200, { 'content-type': 'application/json' }); response.end(JSON.stringify(payload));
    });
    await new Promise<void>(done => store.listen(0, '127.0.0.1', done));
    const storePort = (store.address() as { port: number }).port;
    const env = {
      ...process.env, ORIGIN: origin, HOST: '127.0.0.1', PORT: String(port), YAGURA_STATE_DIRECTORY: join(temporary, 'state'),
      YAGURA_MASU_URL: `https://localhost:${storePort}`, YAGURA_NISSHI_URL: 'https://localhost:1',
      YAGURA_MASU_TOKEN_FILE: join(temporary, 'reader'), YAGURA_NISSHI_TOKEN_FILE: join(temporary, 'reader'),
      YAGURA_MASU_CA_FILE: join(temporary, 'cert.pem'), YAGURA_NISSHI_CA_FILE: join(temporary, 'cert.pem')
    };
    const enroll = () => execFileSync(process.execPath, [join(appDirectory, 'server/cli.ts'), 'enroll'], { env, cwd: appDirectory, encoding: 'utf8' }).trim();
    let logs = '';
    const app = spawn(process.execPath, [join(appDirectory, 'build/index.js')], { env, cwd: appDirectory, stdio: ['ignore', 'pipe', 'pipe'] });
    app.stdout.on('data', chunk => { logs += chunk; }); app.stderr.on('data', chunk => { logs += chunk; });
    const errors: string[] = []; page.on('pageerror', error => errors.push(error.message));
    try {
      await expect.poll(async () => {
        if (app.exitCode !== null) throw new Error(`Production server exited: ${logs}`);
        try { return (await fetch(origin)).status; } catch { return 0; }
      }).toBe(200);
      const cdp = await page.context().newCDPSession(page);
      await cdp.send('WebAuthn.enable');
      const { authenticatorId } = await cdp.send('WebAuthn.addVirtualAuthenticator', { options: authenticatorOptions });
      await use({
        origin, enroll, cdp, authenticatorId, authenticatorOptions,
        state: async () => JSON.parse(await readFile(join(temporary, 'state/state.json'), 'utf8')),
        storeRequests: () => storeRequests,
        register: async (name = 'Laptop') => {
          await page.goto(enroll());
          await page.getByRole('textbox', { name: 'Passkey name (optional)' }).fill(name);
          await page.getByRole('button', { name: 'Register a passkey', exact: true }).click();
          await expect(page).toHaveURL(origin + '/');
        }
      });
      expect(errors).toEqual([]);
    } finally {
      await page.close();
      if (app.exitCode === null && app.signalCode === null) { app.kill('SIGTERM'); await once(app, 'exit'); }
      await new Promise<void>(done => store.close(() => done()));
      await info.attach('production-server.log', { body: logs, contentType: 'text/plain' });
      await rm(temporary, { recursive: true, force: true });
    }
  }
});
export { expect };
