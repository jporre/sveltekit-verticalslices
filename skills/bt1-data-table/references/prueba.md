# Prueba en navegador

`src/routes/<feature>/<feature>.e2e.ts`, junto a la página, con las reglas de `$PLUGIN_ROOT/skills/b2-build-feature/references/prueba-navegador.md` (`$PLUGIN_ROOT`: `SKILL.md`, paso 6). El import de `fixtures.ts` es relativo a la raíz; una ruta dentro de un grupo sube un nivel más.

Los valores de `loginAs` son los que acepta `e2e/fixtures.ts` del proyecto. La prueba de orden usa una columna distinta a la del orden inicial de la tabla: sobre la columna inicial, el primer clic invierte el orden y `aria-sort` no queda en `ascending`.

La tabla es un `grid`: sus celdas tienen rol `gridcell`, no `cell`. `getByRole('cell')` no encuentra ninguna, y un `toHaveCount(0)` sobre ese rol pasa sin comprobar nada.

Datos que la prueba necesita en desarrollo: más de 20 operaciones en la organización del primer usuario, alguna asignada a otra persona, y un segundo usuario de otra organización. Si no existen, créalos en el seed del proyecto.

```ts
import type { Page } from '@playwright/test';
import { expect, pantallaSana, test } from '../../../e2e/fixtures.ts';

const USUARIO = 'ana@demo.cl';
const OTRA_ORGANIZACION = 'bruno@demo.cl';

const tabla = (page: Page) => page.locator('[data-table-id="custodia.operaciones"]');
const filas = (page: Page) => tabla(page).locator('tbody tr:not(.group):has(td:not(.message))');
const controles = (page: Page) => tabla(page).locator('tbody [data-dt-open]');
const estado = (page: Page) => tabla(page).getByRole('status').first();
const medida = (page: Page, rotulo: string) =>
	tabla(page).locator('dt', { hasText: rotulo }).locator('+ dd');
const listo = (page: Page) => expect(estado(page)).not.toContainText(/Cargando|Actualizando/);
const encabezado = (page: Page, rotulo: string) =>
	tabla(page).getByRole('columnheader', { name: new RegExp(`^${rotulo}`) });

async function abrir(page: Page, loginAs: (email: string) => Promise<void>, email: string) {
	await loginAs(email);
	await page.goto('/operaciones');
	await pantallaSana(page);
	await expect(filas(page).first()).toBeVisible();
}

async function filtrar(page: Page, rotulo: string) {
	await tabla(page)
		.getByRole('button', { name: `Filtrar ${rotulo}`, exact: true })
		.click();
	return page.getByRole('dialog', { name: `Filtrar ${rotulo}`, exact: true });
}

test('operaciones: pagina y ordena sin cambiar el total ni la suma', async ({ page, loginAs }) => {
	await abrir(page, loginAs, USUARIO);
	await expect(filas(page)).toHaveCount(20);
	const total = await medida(page, 'Registros').innerText();
	const suma = await medida(page, 'Monto · Suma').innerText();
	const primera = await controles(page).allInnerTexts();

	await tabla(page).getByRole('button', { name: 'Página siguiente' }).click();
	await expect(tabla(page).getByText(/^21–/)).toBeVisible();
	await expect.poll(() => controles(page).allInnerTexts()).not.toEqual(primera);
	await expect(medida(page, 'Registros')).toHaveText(total);
	await expect(medida(page, 'Monto · Suma')).toHaveText(suma);

	const numero = encabezado(page, 'N.º operación');
	await numero.getByRole('button', { name: /^N.º operación/ }).click();
	await expect(numero).toHaveAttribute('aria-sort', 'ascending');
	await expect(tabla(page).getByText(/^1–20 de/)).toBeVisible();
	await listo(page);
	const menor = await controles(page).first().innerText();
	await numero.getByRole('button', { name: /^N.º operación/ }).click();
	await expect(numero).toHaveAttribute('aria-sort', 'descending');
	await expect(controles(page).first()).not.toHaveText(menor);
	await expect(medida(page, 'Monto · Suma')).toHaveText(suma);
	await pantallaSana(page);
});

test('operaciones: busca, filtra y abre el detalle', async ({ page, loginAs }) => {
	await abrir(page, loginAs, USUARIO);
	const total = await medida(page, 'Registros').innerText();
	const numero = await controles(page).first().innerText();

	await tabla(page).getByRole('searchbox', { name: 'Buscar' }).fill(numero);
	await expect(estado(page)).toContainText(`de ${total} registros`);
	await expect(filas(page).first()).toContainText(numero);
	await tabla(page).getByRole('button', { name: 'Limpiar todo' }).click();

	let panel = await filtrar(page, 'Estado');
	await panel.getByRole('checkbox').first().check();
	await panel.getByRole('button', { name: 'Aplicar' }).click();
	await expect(estado(page)).toContainText(`de ${total} registros`);
	await tabla(page).getByRole('button', { name: 'Limpiar todo' }).click();

	for (const [rotulo, desde] of [
		['Activación', '2999-01-01'],
		['Monto', '999999999999']
	]) {
		panel = await filtrar(page, rotulo);
		await panel.getByLabel('Desde').fill(desde);
		await panel.getByRole('button', { name: 'Aplicar' }).click();
		await expect(tabla(page).getByText('Ningún registro coincide con los criterios.')).toBeVisible();
		await expect(medida(page, 'Registros')).toHaveText('0');
		await tabla(page).getByRole('button', { name: 'Limpiar todo' }).click();
		await expect(medida(page, 'Registros')).toHaveText(total);
	}

	await tabla(page).getByRole('checkbox', { name: 'Mis asignaciones' }).check();
	await expect(medida(page, 'Registros')).not.toHaveText(total);
	await tabla(page).getByRole('checkbox', { name: 'Mis asignaciones' }).uncheck();
	await expect(medida(page, 'Registros')).toHaveText(total);

	await listo(page);
	const elegido = await controles(page).first().innerText();
	await controles(page).first().click();
	const ficha = page.getByRole('dialog', { name: 'Detalle' });
	await expect(ficha).toContainText(elegido);
	await ficha.getByRole('button', { name: 'Cerrar' }).click();
	await pantallaSana(page);
});

test('operaciones: encuentra una de otra página, abre su detalle y vuelve', async ({
	page,
	loginAs
}) => {
	await abrir(page, loginAs, USUARIO);
	const primera = await controles(page).first().innerText();
	await tabla(page).getByRole('button', { name: 'Página siguiente' }).click();
	await expect(controles(page).first()).not.toHaveText(primera);
	await listo(page);
	const lejana = await controles(page).first().innerText();
	await tabla(page).getByRole('button', { name: 'Página anterior' }).click();
	await expect(controles(page).first()).toHaveText(primera);
	await expect(tabla(page).getByRole('button', { name: lejana, exact: true })).toHaveCount(0);

	await tabla(page).getByRole('searchbox', { name: 'Buscar' }).fill(lejana);
	await expect(controles(page)).toHaveText([lejana]);
	await controles(page).first().click();
	const ficha = page.getByRole('dialog', { name: 'Detalle' });
	await expect(ficha).toContainText(lejana);
	await ficha.getByRole('button', { name: 'Cerrar' }).click();
	await expect(ficha).toBeHidden();
	await expect(controles(page)).toHaveText([lejana]);
	await pantallaSana(page);
});

test('operaciones: otra organización no ve los datos', async ({ page, loginAs, erroresPagina }) => {
	await abrir(page, loginAs, USUARIO);
	const numero = await controles(page).first().innerText();
	const id = await controles(page).first().getAttribute('data-dt-open');

	await abrir(page, loginAs, OTRA_ORGANIZACION);
	await tabla(page).getByRole('searchbox', { name: 'Buscar' }).fill(numero);
	await expect(filas(page)).toHaveCount(0);

	await page.goto(`/operaciones?ficha=${id}`);
	await expect(page.getByRole('dialog', { name: 'Detalle' }).getByRole('alert')).toBeVisible();
	erroresPagina.length = 0;
});

test('operaciones: sin sesión no entrega datos', async ({ page, erroresPagina }) => {
	await page.goto('/operaciones');
	await expect(filas(page)).toHaveCount(0);
	erroresPagina.length = 0;
});
```

Adapta los rótulos a las columnas de la pantalla y quita los pasos de lo que no tiene (selección, ficha, filtro propio, medidas).

- Sin ficha no hay `data-dt-open`: pon la clave como primera columna, usa `const controles = (page: Page) => filas(page).locator('td:first-child');` y quita los pasos de la ficha y `?ficha=`.
- Sin medidas no hay resumen (`dt`): el total se lee del estado (`24 registros`; con criterios, `1 de 24 registros`) y no se usa `medida`.
- Sin cuadro de búsqueda, la prueba de otra organización compara los identificadores visibles de las dos (con ficha, usa `data-dt-open` si las claves se repiten):

  ```ts
  const propios = await controles(page).allInnerTexts();
  await abrir(page, loginAs, OTRA_ORGANIZACION);
  const ajenos = await controles(page).allInnerTexts();
  expect(ajenos.filter((c) => propios.includes(c))).toEqual([]);
  ```

- Si dos organizaciones repiten claves, busca un dato que solo exista en una de ellas, desde el usuario de la otra. Comprueba primero que su dueño sí lo encuentra.
- Un filtro `boolean` abre radios `Todos`, `Sí` y `No`: elige por nombre.
- Sin segundo usuario de prueba, omite la prueba de otra organización y dilo en el informe: el aislamiento queda sin comprobar.
- Con menos de 20 filas de prueba, la paginación no se comprueba: crea los datos.
- Cero pruebas ejecutadas es una falla.

Para una pantalla en modo `client`, agrega la prueba de `modo.md`.

## Agrupación, exportación y edición

Un caso por función que la pantalla tenga. Los selectores son por rol y por los textos del paquete.

```ts
test('operaciones: agrupa por estado y abre un grupo', async ({ page, loginAs }) => {
	await abrir(page, loginAs, USUARIO);
	const total = await medida(page, 'Registros').innerText();
	await tabla(page).getByRole('button', { name: /^Agrupar/ }).click();
	const panel = page.getByRole('dialog', { name: 'Agrupar' });
	await panel.getByLabel('Agregar campo').selectOption({ label: 'Estado' });
	await page.keyboard.press('Escape');

	const grupo = tabla(page).getByRole('button', { name: /^Estado: / }).first();
	await expect(grupo).toHaveAttribute('aria-expanded', 'false');
	await expect(tabla(page).locator('tbody tr.group').first()).toContainText('Suma');
	await expect(controles(page)).toHaveCount(0);
	await grupo.click();
	await expect(grupo).toHaveAttribute('aria-expanded', 'true');
	await expect(controles(page).first()).toBeVisible();
	await expect(medida(page, 'Registros')).toHaveText(total);

	await tabla(page).getByRole('button', { name: /^Agrupar/ }).click();
	await panel.getByRole('button', { name: 'Quitar Estado de la agrupación' }).click();
	await page.keyboard.press('Escape');
	await expect(tabla(page).locator('tbody tr.group')).toHaveCount(0);
	await pantallaSana(page);
});

test('operaciones: exporta las coincidencias a Excel', async ({ page, loginAs }) => {
	await abrir(page, loginAs, USUARIO);
	const total = await medida(page, 'Registros').innerText();
	await tabla(page).getByRole('button', { name: 'Exportar', exact: true }).click();
	const dialogo = page.getByRole('dialog', { name: 'Exportar' });
	await expect(dialogo.getByText(`Filas a exportar: ${total}`, { exact: true })).toBeVisible();
	const espera = page.waitForEvent('download');
	await dialogo.getByRole('button', { name: 'Descargar' }).click();
	expect((await espera).suggestedFilename()).toBe('operaciones.xlsx');
	await expect(dialogo.getByRole('status')).toHaveText(`Se exportaron ${total} filas.`);
	await pantallaSana(page);
});

test('operaciones: corrige un monto en la celda y queda guardado', async ({ page, loginAs }) => {
	await abrir(page, loginAs, USUARIO);
	const boton = tabla(page).getByRole('button', { name: /^Editar Monto de / }).first();
	const rotulo = (await boton.getAttribute('aria-label'))!.replace('Editar ', '');
	await boton.click();
	const campo = page.getByRole('textbox', { name: rotulo });
	await campo.fill('123456');
	await campo.press('Enter');
	await expect(
		page.getByRole('status').filter({ hasText: `Se guardó ${rotulo}.` })
	).toBeVisible();

	await page.reload();
	await pantallaSana(page);
	await expect(filas(page).filter({ hasText: '123.456' }).first()).toBeVisible();
});
```

- Los totales con la suma exportada o agrupada salen del servidor: no los calcules en la prueba a partir de las filas visibles.
- Exportación y edición tienen su propio permiso. Pruébalo con un usuario que solo lee; si no existe, créalo en el seed. El caso con permiso está arriba.
  - Si la pantalla oculta la función, comprueba que no existe el control y que la ruta de exportación rechaza:

    ```ts
    await abrir(page, loginAs, SOLO_LECTURA);
    await expect(tabla(page).getByRole('button', { name: 'Exportar', exact: true })).toHaveCount(0);
    const respuesta = await page.request.post('/operaciones/exportar', { data: {} });
    expect(respuesta.status()).toBe(403);
    ```

    En edición, comprueba que `getByRole('button', { name: /^Editar Monto de / })` cuenta 0. El comando remoto no tiene una URL estable para llamarlo desde la prueba: su rechazo lo da `requirePermission`.
  - Si la pantalla no puede ocultarla, usa el control y comprueba el mensaje (`No tienes permiso para exportar.` o `No tienes permiso para guardar este cambio.`). Vacía `erroresPagina`.
- La prueba de edición cambia datos de desarrollo: usa un valor reconocible y no dependas de él en otras pruebas.
