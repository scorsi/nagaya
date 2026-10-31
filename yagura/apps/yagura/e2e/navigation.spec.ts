import { test, expect } from './app';

test('navigation preserves reading state and theme follows the saved choice or system', async ({ app, page }, info) => {
  await app.register();
  await page.emulateMedia({ colorScheme: 'light' });
  const theme = page.getByRole('combobox', { name: 'Theme', exact: true });
  await expect(theme).toHaveValue('system');
  await expect(page.locator('html')).toHaveCSS('color-scheme', 'light dark');
  await page.screenshot({ path: info.outputPath('node-state-desktop.png'), fullPage: true });

  await page.setViewportSize({ width: 390, height: 640 });
  const streams = page.getByRole('row').filter({ hasText: 'fresh' }).locator('details');
  await streams.getByText('2 known streams', { exact: true }).click();
  await page.evaluate(() => window.scrollTo(0, 200));
  const scrollY = await page.evaluate(() => window.scrollY);
  expect(scrollY).toBeGreaterThan(0);
  await page.getByRole('button', { name: 'Open navigation', exact: true }).click();
  const navigation = page.getByRole('navigation', { name: 'yagura navigation', exact: true });
  await expect(navigation).toBeVisible();
  await expect(page.getByRole('button', { name: 'Close navigation', exact: true })).toHaveAttribute('aria-expanded', 'true');
  await navigation.getByRole('link', { name: /^Node state/ }).focus();
  await page.keyboard.press('Escape');
  await expect(navigation).toBeHidden();
  await expect(page.getByRole('button', { name: 'Open navigation', exact: true })).toBeFocused();
  await expect(streams).toHaveAttribute('open', '');
  expect(await page.evaluate(() => window.scrollY)).toBe(scrollY);
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(391);
  await page.evaluate(() => window.scrollTo(0, 0));
  await page.screenshot({ path: info.outputPath('node-state-mobile.png'), fullPage: true });

  await theme.selectOption('dark');
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
  await expect(page.locator('html')).toHaveCSS('color-scheme', 'dark');
  await page.reload();
  await expect(theme).toHaveValue('dark');
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
  await page.screenshot({ path: info.outputPath('node-state-dark.png'), fullPage: true });
  await theme.selectOption('light');
  await expect(page.locator('html')).toHaveCSS('color-scheme', 'light');
  await theme.selectOption('system');
  await page.emulateMedia({ colorScheme: 'dark' });
  await page.reload();
  await expect(theme).toHaveValue('system');
  await expect(page.locator('html')).not.toHaveAttribute('data-theme');
  await expect(page.locator('html')).toHaveCSS('color-scheme', 'light dark');
  expect(await page.evaluate(() => matchMedia('(prefers-color-scheme: dark)').matches)).toBe(true);
});
