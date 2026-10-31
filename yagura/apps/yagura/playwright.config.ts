import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: './e2e',
  timeout: 60_000,
  workers: 1,
  forbidOnly: !!process.env.CI,
  use: { browserName: 'chromium', headless: true }
});
