import { test, expect } from './app';

test('account shows the owner and enrolled keys with collapsible bands and a compatible old URL', async ({ app, page }, info) => {
  await app.register('Laptop');
  await page.emulateMedia({ colorScheme: 'light' });
  await page.getByRole('link', { name: 'Account', exact: true }).click();
  await expect(page).toHaveURL(app.origin + '/-/account');
  await expect(page.getByRole('heading', { name: /Account.*owner/ })).toBeVisible();
  const pulse = page.getByRole('region', { name: 'Pulse', exact: true });
  const passkeys = page.getByRole('region', { name: 'Passkeys', exact: true });
  await expect(pulse).toContainText('1 passkeys');
  await expect(passkeys.getByText('Laptop', { exact: true })).toBeVisible();
  await expect(passkeys.getByRole('button', { name: 'Remove Laptop', exact: true })).toBeDisabled();
  await expect(page.getByText(/only one passkey/i)).toBeVisible();
  await page.screenshot({ path: info.outputPath('account-desktop-light.png'), fullPage: true });

  const pulseBand = page.getByRole('link', { name: /^Pulse/ });
  await pulseBand.click();
  await expect(pulse).toBeHidden();
  await expect(pulseBand).toHaveAttribute('aria-expanded', 'false');
  await pulseBand.click();
  await expect(pulse).toBeVisible();
  const passkeysBand = page.getByRole('link', { name: /^Passkeys/ });
  await passkeysBand.click();
  await expect(passkeys).toBeHidden();
  await expect(passkeysBand).toHaveAttribute('aria-expanded', 'false');
  await passkeysBand.click();
  await expect(passkeys).toBeVisible();

  const oldRoute = await page.request.get(app.origin + '/passkeys', { maxRedirects: 0 });
  expect(oldRoute.status()).toBe(303);
  expect(oldRoute.headers().location).toBe('/-/account');
  await page.goto(app.origin + '/passkeys');
  await expect(page).toHaveURL(app.origin + '/-/account');
  await expect(passkeys.getByRole('button', { name: 'Remove Laptop', exact: true })).toBeDisabled();
  await page.setViewportSize({ width: 390, height: 844 });
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(391);
  await page.screenshot({ path: info.outputPath('account-mobile-light.png'), fullPage: true });
  await page.getByRole('button', { name: 'Theme: system. Switch to light', exact: true }).click();
  await page.getByRole('button', { name: 'Theme: light. Switch to dark', exact: true }).click();
  await page.screenshot({ path: info.outputPath('account-mobile-dark.png'), fullPage: true });
  await page.setViewportSize({ width: 1280, height: 800 });
  await page.screenshot({ path: info.outputPath('account-desktop-dark.png'), fullPage: true });
});
