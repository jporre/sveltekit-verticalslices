# Prueba en navegador

Toda pantalla nueva o modificada se prueba en un navegador real antes del PR. Una revisión de tipos, un test unitario o una consulta a la base no reemplazan este paso: los cinco errores que tenía el ejemplo de `SKILL.md` antes de publicarse pasaban los tipos y solo aparecieron en el navegador.

La prueba es código (enfoque CodeMode): el flujo completo se escribe en un archivo y se corre de una vez. No se navega paso a paso con herramientas de clic y captura, porque cada captura entra al contexto y se relee en cada turno.

## Un comando

```bash
bash "$PLUGIN_ROOT/scripts/browser-check.sh" .                              # las pruebas de las carpetas tocadas
bash "$PLUGIN_ROOT/scripts/browser-check.sh" . src/routes/pedidos/pedidos.e2e.ts   # una prueba
bash "$PLUGIN_ROOT/scripts/browser-check.sh" . --pr 123                     # además escribe la línea en el PR
```

Última línea, siempre: `BROWSER_CHECK=pass|fail specs=<n> sha=<commit> secs=<s> log=<ruta> [motivo=<m>]`. Va en el cuerpo del PR. b6 marca BLOCKER un PR con interfaz que no la trae en `pass` para su último commit.

| `motivo` | Qué hacer |
| --- | --- |
| `sin-interfaz` | El cambio no toca `.svelte`, `*.remote.ts`, `columnas.ts`, `consulta.server.ts`, el `+server.ts` de una carpeta `export*` o `descarg*` ni la versión de `@bnexchile/data-table`. No hay nada que probar; la línea queda en `pass`. |
| `sin-pruebas-ejecutadas` | Todas las pruebas quedaron saltadas. Quita el `skip` o el `fixme`. |
| `sin-spec` | Una carpeta de ruta tocada no tiene `*.e2e.ts`, ni propia ni de su feature. Escríbela. |
| `sin-pantallas` | Solo cambió código compartido (`src/lib`) y el repo todavía no tiene ninguna prueba. La línea queda en `pass`. |
| `sin-base`, `base-no-existe` | No se pudo calcular qué cambió. Indica la base con `CI_BASE=<commit>` o pasa los specs como argumentos. |
| `sin-playwright` | El repo no tiene `playwright.config.*`. Corre `browser-check.sh . --crear`. |
| `puerto-ajeno` | El puerto del worktree lo ocupa un servidor de otro checkout. Detén ese servidor. |
| `servidor-no-levanta` | `./dev.sh` no abrió su puerto. El log está en la ruta de `log=`. |

Un cambio en un componente compartido (`src/lib/**/*.svelte`) corre todas las pruebas de `src/routes`. Con cambios sin commit la línea dice `sha=sucio`: sirve para iterar, no como evidencia del PR; la corrida final va con todo en commit.

El script levanta el servidor de ESTE checkout (`./dev.sh` en un worktree), corre Playwright con un proceso y detiene el servidor. Comparte candado con `local-ci.sh`: una corrida pesada a la vez por máquina. Con `fail` imprime las últimas líneas del log; la captura y la traza quedan en `test-results/` y se leen solo si el texto no basta.

## Preparación del repo, una vez

```bash
bash "$PLUGIN_ROOT/scripts/browser-check.sh" . --crear
pnpm add -D @playwright/test && pnpm exec playwright install chromium     # si el repo no lo tiene
```

`--crear` copia lo que falte:

- `playwright.config.ts`: busca `**/*.e2e.ts`, usa `E2E_ORIGIN` como origen y levanta `vite dev` en ese puerto.
- `e2e/fixtures.ts`: `test` con dos fixtures y la función `pantallaSana`.
- `src/lib/components/Region.svelte`: el boundary con nombre (`regiones-y-telemetria.md`).

`loginAs(email)` abre `/api/auth/dev/login-as/<email>`. Ese endpoint es del repo y existe solo en desarrollo (`if (!dev) error(404, 'Not found')`): crea la sesión del usuario de prueba y responde 200. Si el repo inicia sesión de otra forma, se cambia el cuerpo de `loginAs` en `e2e/fixtures.ts` y nada más. Agregar `@playwright/test` a un repo que no lo tiene toca `package.json`: en un carril eso lo hace el coordinador.

## La prueba de una pantalla

`src/routes/pedidos/pedidos.e2e.ts`, junto a la página. El import de `fixtures.ts` es relativo a la raíz del repo: una ruta dentro de un grupo (`src/routes/(app)/pedidos/`) sube un nivel más.

```ts
import { expect, pantallaSana, test } from '../../../e2e/fixtures.ts'

test('pedidos: lista, crea, edita, cancela y elimina', async ({ page, loginAs }) => {
  await loginAs('ana@demo.cl')
  await page.goto('/pedidos')
  await pantallaSana(page)
  await expect(page.getByRole('listitem').filter({ hasText: 'Acme' })).toBeVisible()
  await expect(page.getByText('Pedido de otro usuario')).toHaveCount(0)

  await page.getByRole('button', { name: 'Crear' }).click()
  await expect(page.getByText('Cliente requerido')).toBeVisible()

  await page.getByLabel('Cliente').fill('Initech')
  await page.getByRole('button', { name: 'Crear' }).click()
  const fila = page.getByRole('listitem').filter({ hasText: 'Initech' })
  await expect(fila).toBeVisible()
  await expect(page.getByLabel('Cliente')).toHaveValue('')

  await fila.getByRole('button', { name: 'Editar' }).click()
  await expect(page.getByLabel('Cliente')).toHaveValue('Initech')
  await page.getByRole('button', { name: 'Cancelar' }).click()
  await expect(page.getByLabel('Cliente')).toHaveValue('')

  await fila.getByRole('button', { name: 'Editar' }).click()
  await page.getByLabel('Cliente').fill('Initech 2')
  await page.getByRole('button', { name: 'Guardar' }).click()
  await expect(page.getByRole('listitem').filter({ hasText: 'Initech 2' })).toBeVisible()

  await page.getByLabel('Filtro').selectOption('abierto')
  await page.getByRole('listitem').filter({ hasText: 'Initech 2' }).getByRole('button', { name: 'Eliminar' }).click()
  await expect(page.getByText('Initech 2')).toHaveCount(0)
  await pantallaSana(page)
})

test('pedidos: sin sesión no entrega datos', async ({ page, erroresPagina }) => {
  await page.goto('/pedidos')
  await expect(page.getByText('Acme')).toHaveCount(0)
  erroresPagina.length = 0
})
```

Qué debe cubrir, como mínimo:

1. **Carga sana.** `pantallaSana(page)` exige que ninguna región siga en espera (`[data-region-pending]`) ni en error (`[data-region-error]`). Un boundary esconde la falla detrás de un aviso y la respuesta sigue siendo 200: sin esta línea la prueba pasa con la pantalla rota.
2. **Cada operación de la pantalla**, con su efecto visible: la fila aparece, cambia o desaparece sin recargar. Eso comprueba el refresco en la misma respuesta.
3. **Validación.** Un envío inválido muestra el mensaje del schema.
4. **Formulario en modo crear y en modo editar**, y que cancelar limpia los valores.
5. **Cambio de filtro** sin recarga: los datos corresponden a la selección.
6. **Sin sesión no hay datos.** Según el repo, la página redirige al login o la región muestra «Sesión requerida»; en los dos casos el dato no aparece.
7. **Autorización**, cuando hay datos de otro usuario u organización en la base de prueba: no aparecen.

El fixture `erroresPagina` es automático: la prueba falla si hubo un `pageerror`, un `console.error` o una respuesta HTTP 5xx. Una prueba que provoca un error a propósito lo vacía al final con `erroresPagina.length = 0`.

Selectores por rol y por texto visible (`getByRole`, `getByLabel`), no por clase CSS. Para una región: `page.locator('[data-region="pedidos"]')`.

Los datos que la prueba crea llevan un texto propio y la prueba los elimina. Si la pantalla no puede borrar lo que crea, el dato lleva un sufijo único (`Date.now()`) para que una segunda corrida no choque.

## La prueba de una pantalla con tabla

El archivo completo está en `bt1-data-table/references/prueba.md`; las pruebas propias del modo `client`, en `modo.md`. Debe cubrir:

1. **Paginar y ordenar** sin que cambien el total ni las sumas.
2. **Buscar y filtrar**, incluidos los rangos sin resultados, los filtros propios y «Limpiar todo».
3. **Una fila de otra página**: la búsqueda la encuentra, abre su ficha y, al cerrarla, los criterios siguen.
4. **Otra organización** no ve las filas, ni por búsqueda ni por la dirección de la ficha.
5. **Modo `client`**: explorar no pide filas de nuevo; al vencer la copia, con una versión nueva y sobre los límites vuelve al servidor con los mismos criterios.

Quita lo que la pantalla no tiene (ficha, totales, filtro propio). Crea los datos que falten: más de 20 filas y un usuario de otra organización.

## Cuando falla

1. Lee las líneas que imprimió el script: traen la aserción, lo esperado y lo recibido.
2. Si no basta: `test-results/<prueba>/error-context.md` trae el árbol de la página en el momento de la falla. Léelo antes que la captura.
3. Corrige la pantalla (no la prueba, salvo que el selector esté mal) y corre de nuevo el mismo comando.

| Síntoma en el navegador | Causa habitual |
| --- | --- |
| La fila nueva no aparece | Falta `.updates(get_x)` en el cliente o `requested(get_x, N).refreshAll()` en el servidor |
| La query queda en error después de escribir | El cliente pidió `.updates(...)` y el servidor no atendió esa query |
| El envío no hace nada y el `select` queda inválido | `fields.x.as('select')` sin valor inicial, o un campo cuyos errores no se muestran: pinta `fields.allIssues()` |
| Crear responde «no encontrado» | Se usó `.for(id)` para crear: `for` envía ese `id` al handler |
| La pantalla completa cambia a la página de error al enviar | Falta `try/catch` alrededor de `form.submit()` |
| Cancelar deja los valores del registro | Se cargó con `fields.set(...)`. Usa `.for(id)` y `.as(tipo, valor)` |
| «Reintentar» no recupera la región | `reset` sin `refreshAll()` |
| Región en espera para siempre | Un `await` que nunca resuelve, o un `$derived(await ...)` fuera de la región |

## Antes de reportar

- [ ] `SLICE_CHECK ok`.
- [ ] `LOCAL_CI=pass` con `sha=` igual al último commit.
- [ ] `BROWSER_CHECK=pass` con `sha=` igual al último commit.
- [ ] Las dos líneas están en el cuerpo del PR.
