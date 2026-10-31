import { test, expect } from './app';

test('enrollment previews an unused link and creates a secure session once', async ({ app, page, context, browser }) => {
  const { origin } = app;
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
  await page.getByRole('button', { name: 'Register a passkey', exact: true }).click();
  await expect(page).toHaveURL(origin + '/');
  expect((await context.cookies()).some(cookie => cookie.httpOnly && cookie.secure && cookie.sameSite === 'Strict')).toBe(true);
  const anonymous = await browser.newContext();
  try {
    expect((await anonymous.request.post(origin + '/api/auth/register-options', { headers: { origin }, data: { enrollment: token } })).status()).toBe(401);
  } finally { await anonymous.close(); }
});
