import { test as base, expect, type Page } from '@playwright/test'

const RUIDO = [/\[vite\]/, /hmr/i, /favicon/, /Download the Svelte/i]

type Fixtures = {
  erroresPagina: string[]
  loginAs: (email: string) => Promise<void>
}

export const test = base.extend<Fixtures>({
  erroresPagina: [
    async ({ page }, use) => {
      const errores: string[] = []
      page.on('pageerror', e => errores.push(`pageerror: ${e.message}`))
      page.on('console', m => {
        if (m.type() === 'error' && !RUIDO.some(r => r.test(m.text()))) errores.push(`console.error: ${m.text()}`)
      })
      page.on('response', r => {
        if (r.status() >= 500) errores.push(`HTTP ${r.status()} ${r.request().method()} ${r.url()}`)
      })
      await use(errores)
      expect(errores, 'errores de página, de consola o HTTP 5xx').toEqual([])
    },
    { auto: true },
  ],
  loginAs: async ({ page }, use) => {
    await use(async email => {
      const respuesta = await page.goto(`/api/auth/dev/login-as/${email}`)
      expect(respuesta?.ok(), `login de desarrollo de ${email}`).toBeTruthy()
    })
  },
})

export async function pantallaSana(page: Page) {
  if (!(await page.locator('[data-region], [data-region-pending], [data-region-error]').count())) await page.waitForLoadState('networkidle')
  await expect(page.locator('[data-region-pending]')).toHaveCount(0)
  await expect(page.locator('[data-region-error]')).toHaveCount(0)
}

export { expect }
