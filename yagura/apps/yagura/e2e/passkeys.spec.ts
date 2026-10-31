import { test, expect } from './app';

test('discoverable login rejects the wrong owner then accepts a fresh assertion', async ({ app, page }) => {
  const { origin } = app;
  await app.register();
  await page.getByRole('button', { name: 'Sign out', exact: true }).click();
  await expect(page).toHaveURL(origin + '/login');
  await page.route('**/api/auth/login', async route => {
    const input = route.request().postDataJSON(); input.response.response.userHandle = Buffer.from('different-owner').toString('base64url');
    await route.continue({ postData: JSON.stringify(input) });
  });
  const invalidLogin = page.waitForResponse(response => response.url() === origin + '/api/auth/login');
  await page.getByRole('button', { name: 'Sign in with a passkey' }).click(); expect((await invalidLogin).status()).toBe(401);
  await expect(page.getByRole('alert')).toBeVisible(); await page.unroute('**/api/auth/login');
  const loginOptions = page.waitForResponse(response => response.url() === origin + '/api/auth/login-options');
  await page.getByRole('button', { name: 'Sign in with a passkey' }).click();
  expect((await (await loginOptions).json()).allowCredentials ?? []).toHaveLength(0);
  await expect(page).toHaveURL(origin + '/');
});

test('passkey management protects the last key and removing a key revokes sessions', async ({ app, page, context, browser }) => {
  const { origin, cdp } = app;
  await app.register();
  await page.getByRole('link', { name: 'Passkeys', exact: true }).click();
  await expect(page.getByRole('button', { name: 'Remove Laptop', exact: true })).toBeDisabled();
  expect((await context.request.post(origin + '/api/auth/remove-passkey', { headers: { origin }, data: { id: (await app.state()).credentials[0].id } })).status()).toBe(409);
  await cdp.send('WebAuthn.removeVirtualAuthenticator', { authenticatorId: app.authenticatorId });
  await cdp.send('WebAuthn.addVirtualAuthenticator', { options: app.authenticatorOptions });
  await page.getByRole('textbox', { name: 'Passkey name (optional)' }).fill('Phone');
  const [added] = await Promise.all([page.waitForResponse(response => response.url() === origin + '/api/auth/register'), page.getByRole('button', { name: 'Add passkey', exact: true }).click()]);
  expect(added.ok()).toBe(true); await expect(page).toHaveURL(origin + '/'); expect((await app.state()).credentials).toHaveLength(2);
  const other = await browser.newContext({ storageState: await context.storageState() });
  try {
    const otherPage = await other.newPage(); await otherPage.goto(origin); await expect(otherPage).toHaveURL(origin + '/');
    await page.getByRole('link', { name: 'Passkeys', exact: true }).click(); await expect(page.getByRole('button', { name: 'Remove Phone', exact: true })).toBeVisible();
    page.once('dialog', dialog => dialog.accept()); await page.getByRole('button', { name: 'Remove Laptop', exact: true }).click();
    await expect(page).toHaveURL(origin + '/login'); expect((await app.state()).credentials.map(key => key.name)).toEqual(['Phone']);
    expect(Object.keys((await app.state()).sessions)).toHaveLength(0); await otherPage.reload(); await expect(otherPage).toHaveURL(origin + '/login');
  } finally { await other.close(); }
  await page.getByRole('button', { name: 'Sign in with a passkey' }).click(); await expect(page).toHaveURL(origin + '/');
});

test('host recovery revokes the current browser session', async ({ app, page }) => {
  await app.register();
  app.enroll();
  await page.reload();
  await expect(page).toHaveURL(app.origin + '/login');
});
