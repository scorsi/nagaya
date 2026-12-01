import { test, expect } from './app';

test('USB passkey enrollment previews an unused link and creates a secure session once', async ({ app, page, context, browser }) => {
  const { origin } = app;
  await app.cdp.send('WebAuthn.removeVirtualAuthenticator', { authenticatorId: app.authenticatorId });
  const { authenticatorId } = await app.cdp.send('WebAuthn.addVirtualAuthenticator', { options: { ...app.authenticatorOptions, transport: 'usb' } });
  await page.goto(origin);
  await expect(page).toHaveURL(origin + '/login');
  expect((await context.request.post(origin + '/api/auth/login-options', { headers: { origin: 'https://foreign.invalid' }, data: {} })).status()).toBe(403);
  const enrollmentURL = app.enroll();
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
  const registrationOptions = page.waitForResponse(response => response.url() === origin + '/api/auth/register-options');
  await page.getByRole('button', { name: 'Register a passkey', exact: true }).click();
  const options = await (await registrationOptions).json();
  expect(options.pubKeyCredParams).toEqual([{ alg: -7, type: 'public-key' }, { alg: -257, type: 'public-key' }]);
  expect(options.authenticatorSelection).toMatchObject({ residentKey: 'required', userVerification: 'required' });
  expect(options.attestation).toBe('none');
  // Apple's passkey API (Firefox/Zen on macOS) hangs on an empty displayName.
  expect(options.user).toMatchObject({ name: 'owner', displayName: 'owner' });
  await expect(page).toHaveURL(origin + '/');
  const { credentials } = await app.cdp.send('WebAuthn.getCredentials', { authenticatorId });
  expect(credentials).toHaveLength(1); expect(credentials[0].isResidentCredential).toBe(true);
  expect((await context.cookies()).some(cookie => cookie.httpOnly && cookie.secure && cookie.sameSite === 'Strict')).toBe(true);
  const anonymous = await browser.newContext();
  try {
    expect((await anonymous.request.post(origin + '/api/auth/register-options', { headers: { origin }, data: { enrollment: token } })).status()).toBe(401);
  } finally { await anonymous.close(); }
});
