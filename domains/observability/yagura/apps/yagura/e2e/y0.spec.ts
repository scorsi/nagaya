import { test, expect } from '@playwright/test';
import { execFileSync, spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { createServer } from 'node:https';
import { createServer as createPortServer } from 'node:net';
import { tmpdir } from 'node:os';
import { resolve, join } from 'node:path';

test('Y0 passkeys, recovery and node state against HTTPS stores', async ({ browser }, info) => {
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
    streams: [stream('fresh', now), stream('silent', now - 1_200_000_000_000n)],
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
  const state = async () => JSON.parse(await readFile(join(temporary, 'state/state.json'), 'utf8'));
  let logs = '';
  const app = spawn(process.execPath, [join(appDirectory, 'build/index.js')], { env, cwd: appDirectory, stdio: ['ignore', 'pipe', 'pipe'] });
  app.stdout.on('data', chunk => { logs += chunk; }); app.stderr.on('data', chunk => { logs += chunk; });
  const context = await browser.newContext();
  try {
    await expect.poll(async () => {
      if (app.exitCode !== null) throw new Error(`Production server exited: ${logs}`);
      try { return (await fetch(origin)).status; } catch { return 0; }
    }).toBe(200);
    const page = await context.newPage();
    const errors: string[] = []; page.on('pageerror', error => errors.push(error.message));
    const cdp = await context.newCDPSession(page);
    await cdp.send('WebAuthn.enable');
    const options = { protocol: 'ctap2' as const, transport: 'internal' as const, hasResidentKey: true, hasUserVerification: true, isUserVerified: true, automaticPresenceSimulation: true };
    const first = await cdp.send('WebAuthn.addVirtualAuthenticator', { options });
    await page.goto(origin);
    await expect(page).toHaveURL(origin + '/login');
    expect((await context.request.post(origin + '/api/auth/login-options', { headers: { origin: 'https://foreign.invalid' }, data: {} })).status()).toBe(403);

    const enrollmentURL = enroll();
    const token = new URL(enrollmentURL).hash.slice(1);
    await page.goto(enrollmentURL);
    await expect(page.getByText('Account:', { exact: false })).toBeVisible();
    await expect(page.locator('body')).toContainText(/Account: owner\. Link expires \d{4}-/);
    for (let i = 0; i < 2; i++) {
      const preview = await context.request.post(origin + '/api/auth/enrollment-info', { headers: { origin }, data: { enrollment: token } });
      expect(preview.status()).toBe(200); expect((await preview.json()).owner).toBe('owner');
    }
    await page.goto(enrollmentURL);
    await page.getByRole('textbox', { name: 'Passkey name (optional)' }).fill('Laptop');
    await page.getByRole('button', { name: 'Register a passkey', exact: true }).click();
    await expect(page).toHaveURL(origin + '/');
    await expect(page.getByRole('heading', { name: 'yagura · node state' })).toBeVisible();
    const fresh = page.getByRole('row').filter({ hasText: 'fresh' });
    await expect(fresh).toContainText('receiving'); await expect(fresh).toContainText('Paused');
    const silent = page.getByRole('row').filter({ hasText: 'silent' });
    await expect(silent.getByRole('cell').nth(1)).toHaveText('silent');
    await expect(silent).toContainText('Unknown (no snapshot)');
    await expect(page.locator('body')).toContainText('Store unavailable or invalid response');
    await expect(page.locator('body')).toContainText('last accepted snapshot');
    await expect(page.locator('body')).not.toContainText('e2e-reader-token'); expect(storeRequests).toBeGreaterThan(0);
    expect((await context.cookies()).some(cookie => cookie.httpOnly && cookie.secure && cookie.sameSite === 'Strict')).toBe(true);
    const anonymous = await browser.newContext();
    try {
      expect((await anonymous.request.post(origin + '/api/auth/register-options', { headers: { origin }, data: { enrollment: token } })).status()).toBe(401);
    } finally { await anonymous.close(); }

    await page.setViewportSize({ width: 390, height: 844 });
    const layout = await page.evaluate(() => {
      const scroll = document.querySelector('.scroll')!;
      return { viewport: innerWidth, document: document.documentElement.scrollWidth, container: scroll.clientWidth, content: scroll.scrollWidth };
    });
    expect(layout.document).toBeLessThanOrEqual(layout.viewport + 1); expect(layout.content).toBeGreaterThan(layout.container);
    await page.screenshot({ path: info.outputPath('node-state-mobile.png'), fullPage: true });
    await page.getByRole('link', { name: 'Passkeys', exact: true }).click();
    await expect(page.getByRole('button', { name: 'Remove Laptop', exact: true })).toBeDisabled();
    expect((await context.request.post(origin + '/api/auth/remove-passkey', { headers: { origin }, data: { id: (await state()).credentials[0].id } })).status()).toBe(409);
    await cdp.send('WebAuthn.removeVirtualAuthenticator', { authenticatorId: first.authenticatorId });
    await cdp.send('WebAuthn.addVirtualAuthenticator', { options });
    await page.getByRole('textbox', { name: 'Passkey name (optional)' }).fill('Phone');
    const [added] = await Promise.all([page.waitForResponse(response => response.url() === origin + '/api/auth/register'), page.getByRole('button', { name: 'Add passkey', exact: true }).click()]);
    expect(added.ok()).toBe(true); await expect(page).toHaveURL(origin + '/'); expect((await state()).credentials).toHaveLength(2);
    await page.getByRole('button', { name: 'Sign out', exact: true }).click(); await expect(page).toHaveURL(origin + '/login');

    await page.route('**/api/auth/login', async route => {
      const input = route.request().postDataJSON(); input.response.response.userHandle = Buffer.from('different-owner').toString('base64url');
      await route.continue({ postData: JSON.stringify(input) });
    });
    const invalidLogin = page.waitForResponse(response => response.url() === origin + '/api/auth/login');
    await page.getByRole('button', { name: 'Sign in with a passkey' }).click(); expect((await invalidLogin).status()).toBe(401);
    await expect(page.getByRole('alert')).toBeVisible(); await page.unroute('**/api/auth/login');
    const loginOptions = page.waitForResponse(response => response.url() === origin + '/api/auth/login-options');
    await page.getByRole('button', { name: 'Sign in with a passkey' }).click();
    expect((await (await loginOptions).json()).allowCredentials ?? []).toHaveLength(0); await expect(page).toHaveURL(origin + '/');

    const other = await browser.newContext({ storageState: await context.storageState() });
    try {
      const otherPage = await other.newPage(); await otherPage.goto(origin); await expect(otherPage).toHaveURL(origin + '/');
      await page.getByRole('link', { name: 'Passkeys', exact: true }).click(); await expect(page.getByRole('button', { name: 'Remove Phone', exact: true })).toBeVisible();
      page.once('dialog', dialog => dialog.accept()); await page.getByRole('button', { name: 'Remove Laptop', exact: true }).click();
      await expect(page).toHaveURL(origin + '/login'); expect((await state()).credentials.map((key: { name: string }) => key.name)).toEqual(['Phone']);
      expect(Object.keys((await state()).sessions)).toHaveLength(0); await otherPage.reload(); await expect(otherPage).toHaveURL(origin + '/login');
    } finally { await other.close(); }
    await page.getByRole('button', { name: 'Sign in with a passkey' }).click(); await expect(page).toHaveURL(origin + '/');
    enroll(); await page.reload(); await expect(page).toHaveURL(origin + '/login');
    expect(errors).toEqual([]);
  } finally {
    await context.close();
    if (app.exitCode === null && app.signalCode === null) { app.kill('SIGTERM'); await once(app, 'exit'); }
    await new Promise<void>(done => store.close(() => done()));
    await info.attach('production-server.log', { body: logs, contentType: 'text/plain' });
    await rm(temporary, { recursive: true, force: true });
  }
});
