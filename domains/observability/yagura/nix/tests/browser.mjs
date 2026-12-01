// Real WebAuthn against the packaged service; the stores and TLS links are real in this VM.
import assert from 'node:assert/strict';
import { readFile, writeFile } from 'node:fs/promises';
import { chromium, expect } from '@playwright/test';

const mode = process.argv[2];
const origin = 'http://localhost:9480';
const browser = await chromium.launch({ headless: true });
const context = await browser.newContext(mode === 'enroll' ? {} : { storageState: '/tmp/yagura-browser.json' });
try {
  const page = await context.newPage();
  if (mode === 'enroll') {
    const cdp = await context.newCDPSession(page);
    await cdp.send('WebAuthn.enable');
    await cdp.send('WebAuthn.addVirtualAuthenticator', { options: { protocol: 'ctap2', transport: 'internal', hasResidentKey: true, hasUserVerification: true, isUserVerified: true, automaticPresenceSimulation: true } });
    await page.goto((await readFile('/tmp/yagura-enrollment', 'utf8')).trim());
    await expect(page.getByText('Account:', { exact: false })).toBeVisible();
    await page.getByRole('button', { name: 'Register a passkey', exact: true }).click();
    await expect(page).toHaveURL(origin + '/');
    const nodeA = page.getByRole('row').filter({ hasText: 'node-a' });
    await expect(nodeA).toHaveCount(2);
    for (const row of await nodeA.all()) {
      await expect(row.getByRole('cell').nth(1)).toHaveText('receiving');
      await expect(row.getByRole('cell').nth(3)).toContainText('Paused');
      await expect(row.getByRole('cell').nth(3)).toContainText('1024 / 4096');
    }
    const nodeB = page.getByRole('row').filter({ hasText: 'node-b' });
    await expect(nodeB).toHaveCount(2);
    for (const row of await nodeB.all()) {
      await expect(row.getByRole('cell').nth(1)).toHaveText('receiving');
      await expect(row.getByRole('cell').nth(3)).toContainText('Running');
    }
    for (const name of ['masu', 'nisshi']) await expect(page.getByRole('region', { name })).toContainText(/Free disk: [1-9][0-9]* bytes/);
    const text = await page.locator('body').innerText();
    assert(!text.includes('test-reader-token'));
    assert(!text.includes('Unknown (no snapshot)'));
    await page.getByRole('link', { name: 'Account', exact: true }).click();
    await expect(page).toHaveURL(origin + '/-/account');
    await expect(page.getByRole('heading', { name: 'Account owner', exact: true })).toBeVisible();
    await expect(page.getByRole('region', { name: 'Passkeys', exact: true }).getByRole('listitem')).toHaveCount(1);
    await page.goto(origin + '/passkeys');
    await expect(page).toHaveURL(origin + '/-/account');
    await page.goto(origin);
    await context.storageState({ path: '/tmp/yagura-browser.json' });
    await writeFile('/tmp/yagura-page.txt', text);
  } else {
    await page.goto(origin);
    if (mode === 'silent') {
      const rows = page.getByRole('row').filter({ hasText: /node-[ab]/ });
      await expect(rows).toHaveCount(4);
      for (const row of await rows.all()) await expect(row.getByRole('cell').nth(1)).toHaveText('silent');
    } else if (mode === 'unreachable') {
      await expect(page.getByRole('region', { name: 'nisshi' })).toContainText('Store unavailable or invalid response. Node state is unknown.');
      await expect(page.getByRole('region', { name: 'masu' }).getByRole('table')).toBeVisible();
    } else throw new Error(`Unknown browser test mode ${mode}`);
  }
  console.log(`PASS vm-node-state browser ${mode}`);
} finally { await context.close(); await browser.close(); }
