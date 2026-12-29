import { defineConfig } from '@playwright/test'

const ORIGIN = process.env.E2E_ORIGIN ?? 'http://localhost:5173'
const PORT = Number(new URL(ORIGIN).port)

export default defineConfig({
  testDir: '.',
  testMatch: '**/*.e2e.ts',
  testIgnore: ['**/node_modules/**', '**/.svelte-kit/**', 'build/**'],
  timeout: 60_000,
  expect: { timeout: 10_000 },
  reporter: 'line',
  webServer: {
    command: `pnpm exec vite dev --port ${PORT} --strictPort`,
    port: PORT,
    reuseExistingServer: true,
    timeout: 120_000,
  },
  use: { baseURL: ORIGIN, locale: 'es-CL', screenshot: 'only-on-failure', trace: 'retain-on-failure' },
})
