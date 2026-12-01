import { test, expect } from './app';

test('node state shows delivery and stale snapshots without exposing reader credentials', async ({ app, page }, info) => {
  await app.register();
  await expect(page.getByRole('heading', { name: 'yagura · node state' })).toBeVisible();
  const fresh = page.getByRole('row').filter({ hasText: 'fresh' });
  await expect(fresh).toHaveCount(1);
  await expect(fresh.getByRole('cell').nth(1)).toHaveText('receiving');
  await expect(fresh.getByText('Paused', { exact: true })).toHaveCount(1);
  await fresh.getByText('2 known streams', { exact: true }).click();
  const streams = fresh.locator('details');
  await expect(streams.getByRole('listitem')).toHaveCount(2);
  await expect(streams).toContainText(Buffer.alloc(16, 1).toString('base64'));
  await expect(streams).toContainText(Buffer.alloc(16, 3).toString('base64'));
  await expect(streams).toContainText('Ack 7'); await expect(streams).toContainText('Ack 42');
  const silent = page.getByRole('row').filter({ hasText: 'silent' });
  await expect(silent.getByRole('cell').nth(1)).toHaveText('silent');
  await expect(silent).toContainText('Unknown (no snapshot)');
  await expect(page.locator('body')).toContainText('Store unavailable or invalid response');
  await expect(page.locator('body')).toContainText('last accepted snapshot');
  await expect(page.locator('body')).not.toContainText('e2e-reader-token'); expect(app.storeRequests()).toBeGreaterThan(0);
  await page.setViewportSize({ width: 390, height: 844 });
  const layout = await page.evaluate(() => {
    const scroll = document.querySelector('.scroll')!;
    return { viewport: innerWidth, document: document.documentElement.scrollWidth, container: scroll.clientWidth, content: scroll.scrollWidth };
  });
  expect(layout.document).toBeLessThanOrEqual(layout.viewport + 1); expect(layout.content).toBeGreaterThan(layout.container);
  await page.screenshot({ path: info.outputPath('node-state-mobile.png'), fullPage: true });
});
