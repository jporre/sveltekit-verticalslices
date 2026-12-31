# Modo de ejecución: `server` o `client`

`server`: cada búsqueda, filtro, orden y página la resuelve la base. `client`: la tabla descarga una vez el conjunto completo autorizado y lo explora en el navegador.

**El defecto es `server`.** `client` es una optimización que se demuestra, no que se supone.

## Antes de proponer `client`

Pide estos cinco datos, medidos sobre el conjunto autorizado de quien consulta:

1. **Filas.** Cantidad hoy y cuánto crece.
2. **Peso.** Bytes de la copia completa (`jsonBytes(filas)` de `@bnexchile/data-table/server`).
3. **Cambio.** Cada cuánto cambian los datos y si existe una versión o fecha de actualización.
4. **Permisos por fila.** Si dos personas de la organización ven filas distintas y si un permiso revocado debe surtir efecto al instante.
5. **Medición comparativa** del mismo recorrido en ambos modos, con las mismas condiciones: primera carga, búsquedas, filtros y cambios de orden habituales, espera acumulada, idas y vueltas, bytes transferidos, memoria máxima del navegador, costo en la base y relecturas por vencimiento.

## Decisión

Aplica la primera fila que calce.

| Condición | Modo | `motivo` |
| --- | --- | --- |
| El proyecto impone `server` (`CLAUDE.md`, documentación o el dueño) | `server` | `proyecto-impone-server` |
| La pantalla muestra totales o medidas (`aggregates`) | `server` | `requiere-totales` |
| Los permisos por fila cambian o revocarlos debe surtir efecto al instante | `server` | `permisos` |
| Los datos cambian mientras la persona los usa (operación del día a día) | `server` | `dato-cambiante` |
| Falta alguno de los cinco datos | `server` | `sin-medicion` |
| El conjunto crece y alcanzará los límites, o ya los supera | `server` | `excede-limites` |
| La medición no mejora el recorrido, o empeora la primera carga, la memoria o el costo más de lo aceptable | `server` | `sin-ventaja` |
| Nada de lo anterior | `client` | `ventaja-medida` |

Tener pocas filas no basta. Sin evidencia no preguntes dos veces: usa `server` y sigue. Vuelve a evaluar cuando cambien las columnas, la consulta, los permisos o el uso.

## Dejar la decisión escrita

La primera línea de `+page.svelte` abre este bloque. Una línea por clave, en este orden, sin claves nuevas; `-` si el dato no se tiene.

```svelte
<!--
bt1-modo
modo: server | client
motivo: proyecto-impone-server | requiere-totales | permisos | dato-cambiante | sin-medicion | excede-limites | sin-ventaja | ventaja-medida
filas: <número o ->
bytes: <número o ->
cambios: <frecuencia o ->
permisos-por-fila: <si | no | ->
medicion: <resumen de la comparación y dónde está, o ->
decidido: <yyyy-MM-dd>
-->
```

## Generar una pantalla `client`

Parte de la pantalla `server` y cambia cuatro cosas. Los límites y la política viven en `data.remote.ts`; el servidor los comprueba antes de enviar la copia y, si el conjunto no cabe, responde la página normal con los mismos criterios.

`data.remote.ts`, para un catálogo de tipos:

```ts
import { query } from '$app/server';
import type { Limits } from '@bnexchile/data-table';
import { optionsSchema, tableSchema, totalsSchema } from '@bnexchile/data-table/server';
import { requirePermission } from '#lib/server/auth.ts';
import { columnas } from './columnas.ts';
import * as consulta from './consulta.server.ts';

const LIMITES: Limits = { maxRows: 500, maxBytes: 100_000, maxAgeMs: 10 * 60_000 };
const config = { columns: columnas };

async function quien() {
	const usuario = await requirePermission('ver:tipos');
	return { org: usuario.organizacionId, id: usuario.id };
}

export const get_pantalla_tipos = query(async () => {
	const { org, id } = await quien();
	return { sesion: `${org}:${id}`, limites: LIMITES };
});
export const get_tipos = query(tableSchema(config), async (q) =>
	consulta.catalogo(await quien(), q, LIMITES)
);
export const get_totales = query(totalsSchema(config), async (q) =>
	consulta.totales(await quien(), q)
);
// El cursor de las opciones es una posición: uno alterado responde 400, no 500.
export const get_opciones = query(
	optionsSchema(config).refine((q) => /^\d{1,9}$/.test(q.cursor ?? '0'), 'Cursor inválido'),
	async (q) => consulta.opciones(await quien(), q)
);
export const get_version_tipos = query(async () => consulta.version(await quien()));
```

En `consulta.server.ts`, además de `pagina`, `totales` y `opciones` (sin filtro propio), la versión y la descarga. La versión cambia cuando cambia cualquier fila visible; usa la columna de actualización del esquema o un contador que suban las escrituras.

PostgreSQL:

```ts
import type { Limits, TableQuery, TableResult } from '@bnexchile/data-table';
import { completeSet } from '@bnexchile/data-table/server';

export async function version(quien: Quien): Promise<string> {
	const [fila] = await db
		.select({
			v: sql<string>`count(*) || ':' || coalesce(max(${tipos.actualizado})::text, '')`
		})
		.from(tipos)
		.where(condicion(quien));
	return fila.v;
}

export async function catalogo(
	quien: Quien,
	q: TableQuery,
	limites: Limits
): Promise<TableResult<Tipo>> {
	const completo = await completeSet<Tipo>(
		q,
		{ ...limites, version: await version(quien) },
		(take) =>
			db.select(CAMPOS).from(tipos).where(condicion(quien)).orderBy(asc(tipos.id)).limit(take)
	);
	return completo ?? pagina(quien, q);
}
```

MongoDB:

```ts
import type { Limits, TableQuery, TableResult } from '@bnexchile/data-table';
import { completeSet } from '@bnexchile/data-table/server';

export async function version(quien: Quien): Promise<string> {
	const [fila] = await coleccion
		.aggregate([
			{ $match: filtro(quien) },
			{ $group: { _id: null, n: { $sum: 1 }, ultima: { $max: '$actualizado' } } }
		])
		.toArray();
	return `${fila?.n ?? 0}:${fila?.ultima?.toISOString?.() ?? ''}`;
}

export async function catalogo(
	quien: Quien,
	q: TableQuery,
	limites: Limits
): Promise<TableResult<Tipo>> {
	const completo = await completeSet<Tipo>(
		q,
		{ ...limites, version: await version(quien) },
		async (take) =>
			(await coleccion.find(filtro(quien)).sort({ _id: 1 }).limit(take).toArray()).map(aFila)
	);
	return completo ?? pagina(quien, q);
}
```

La función de carga aplica la autorización, pero no la búsqueda ni los filtros. En el navegador el desempate compara `id` como número o por código de carácter; en PostgreSQL, un `id` de texto se ordena con `COLLATE "C"`. La búsqueda local solo mira las columnas `searchable` y los números se comparan como número de JavaScript.

`+page.svelte`:

```svelte
<!--
bt1-modo
modo: client
motivo: ventaja-medida
filas: 120
bytes: 18400
cambios: una vez al mes
permisos-por-fila: no
medicion: 10 cambios de criterio, 2,1 s en server y 0,1 s en client; primera carga +40 ms
decidido: 2026-01-15
-->
<script lang="ts">
	import { DataTable } from '@bnexchile/data-table';
	import Region from '#lib/components/Region.svelte';
	import { ZONA, columnas } from './columnas.ts';
	import {
		get_opciones,
		get_pantalla_tipos,
		get_tipos,
		get_totales,
		get_version_tipos
	} from './data.remote.ts';

	const version = $derived(get_version_tipos());
</script>

<svelte:window onfocus={() => version.refresh()} />

<Region nombre="tipos">
	{const pantalla = $derived(await get_pantalla_tipos())}
	<DataTable
		id="custodia.tipos"
		session={pantalla.sesion}
		title="Tipos de documento"
		columns={columnas}
		timeZone={ZONA}
		query={get_tipos}
		totals={get_totales}
		options={get_opciones}
		execution={{ mode: 'client', ...pantalla.limites }}
		version={version.current}
	/>
</Region>
```

`get_opciones` solo hace falta si un filtro `select` o `multi-select` no tiene `options` fijas. Si ninguno la necesita, quítala de `data.remote.ts`, de la pantalla, de la consulta y de las expresiones regulares de las pruebas.

`totals` y `options` solo se usan si la tabla cae al servidor. Después de una escritura propia llama a `version.refresh()`.

Prueba adicional en `<feature>.e2e.ts`: la exploración no pide filas de nuevo. Con las columnas `nombre` (`searchable`) y `area` (`filter: 'select'`), y más de 20 filas:

```ts
test('tipos: explora el conjunto completo sin pedir filas de nuevo', async ({ page, loginAs }) => {
	let pedidas = 0;
	page.on('request', (r) => {
		if (/\/(get_tipos|get_totales|get_opciones)$/.test(new URL(r.url()).pathname))
			pedidas++;
	});
	await loginAs('ana@demo.cl');
	await page.goto('/tipos');
	await pantallaSana(page);
	const tabla = page.locator('[data-table-id="custodia.tipos"]');
	const estado = tabla.getByRole('status').first();
	await expect(estado).toContainText('Conjunto completo');
	const iniciales = pedidas;
	expect(iniciales).toBeGreaterThan(0);

	await tabla.getByRole('button', { name: 'Página siguiente' }).click();
	await expect(tabla.getByText(/^21–/)).toBeVisible();
	await tabla.getByRole('button', { name: /^Nombre/ }).click();
	await expect(tabla.getByRole('columnheader', { name: /^Nombre/ })).toHaveAttribute(
		'aria-sort',
		'ascending'
	);
	const nombre = await tabla.locator('tbody tr td').nth(1).innerText();
	await tabla.getByRole('searchbox', { name: 'Buscar' }).fill(nombre);
	await expect(estado).toContainText(' de ');
	await tabla.getByRole('button', { name: /^Filtrar Área/ }).click();
	const panel = page.getByRole('dialog', { name: 'Filtrar Área' });
	await panel.getByRole('radio').first().check();
	await panel.getByRole('button', { name: 'Aplicar' }).click();
	await expect(tabla.getByRole('button', { name: 'Quitar filtro Área' })).toBeVisible();

	expect(pedidas).toBe(iniciales);
});
```

`nth(1)` es la columna del nombre: ajústalo al orden de las columnas.

### Vencimiento, versión nueva y límites

Tres pruebas más en el mismo archivo. Usan los localizadores de `prueba.md` y entran con el usuario de la segunda organización (`OTRA_ORGANIZACION`): las dos últimas escriben en sus datos y los dejan como estaban.

```ts
function contar(page: Page) {
	const leido = { pedidas: 0 };
	page.on('request', (r) => {
		if (/\/(get_tipos|get_totales|get_opciones)$/.test(new URL(r.url()).pathname)) leido.pedidas++;
	});
	return leido;
}

const buscador = (page: Page) => tabla(page).getByRole('searchbox', { name: 'Buscar' });

test('tipos: al vencer la copia vuelve al servidor con los mismos criterios', async ({
	page,
	loginAs
}) => {
	const leido = contar(page);
	await page.clock.install();
	await abrir(page, loginAs, OTRA_ORGANIZACION);
	await expect(estado(page)).toContainText('Conjunto completo');
	await buscador(page).fill('factura');
	await expect(estado(page)).toContainText('3 de 36 registros');
	const antes = leido.pedidas;

	await page.clock.fastForward('10:01');

	await expect(estado(page)).not.toContainText('Conjunto completo');
	await expect(estado(page)).toContainText('3 de 36 registros');
	await expect(buscador(page)).toHaveValue('factura');
	expect(leido.pedidas).toBeGreaterThan(antes);
});

test('tipos: con una versión nueva vuelve al servidor con los mismos criterios', async ({
	page,
	loginAs
}) => {
	await abrir(page, loginAs, OTRA_ORGANIZACION);
	await buscador(page).fill('factura');
	await expect(estado(page)).toContainText('3 de 36 registros');
	await encabezado(page, 'Nombre')
		.getByRole('button', { name: /^Nombre/ })
		.click();
	await expect(encabezado(page, 'Nombre')).toHaveAttribute('aria-sort', 'ascending');
	const locales = await controles(page).allInnerTexts();

	try {
		await agregar('Factura de prueba');
		// Al volver a la pestaña la pantalla pregunta la versión vigente.
		await page.evaluate(() => window.dispatchEvent(new Event('focus')));
		await expect(estado(page)).toContainText('4 de 37 registros');
		await expect(estado(page)).not.toContainText('Conjunto completo');
		await expect(buscador(page)).toHaveValue('factura');
		// El servidor ordena igual que la exploración local.
		await expect
			.poll(async () => (await controles(page).allInnerTexts()).filter((c) => c !== CODIGO))
			.toEqual(locales);
	} finally {
		await quitar();
	}
});

test('tipos: si el conjunto excede los límites, pagina en el servidor', async ({
	page,
	loginAs
}) => {
	const leido = contar(page);
	try {
		// Una sola fila que pesa más que `maxBytes`.
		await agregar('x'.repeat(100_000));
		await abrir(page, loginAs, OTRA_ORGANIZACION);
		await expect(estado(page)).toContainText('37 registros');
		await expect(estado(page)).not.toContainText('Conjunto completo');
		const antes = leido.pedidas;
		await buscador(page).fill('factura');
		await expect(estado(page)).toContainText('3 de 37 registros');
		expect(leido.pedidas).toBeGreaterThan(antes);
	} finally {
		await quitar();
	}
});
```

`agregar` y `quitar` escriben con la conexión de datos del proyecto, contra la base de desarrollo, y suben la versión. La fila usa un `id` y un código (`CODIGO`) que nada más usa; `agregar` la quita primero, por si una corrida anterior quedó a medias. Cierra la conexión con `test.afterAll`. Adapta los campos de la fila y la forma en que la versión sube. Con una versión derivada de la columna de actualización, basta escribir esa columna.

PostgreSQL:

```ts
const ID = 999_999;
const CODIGO = 'T-999';
const ORG = 'B';

const subirVersion = () =>
	db
		.insert(catalogos)
		.values({ org: ORG, version: VERSION_INICIAL + 1 })
		.onConflictDoUpdate({
			target: catalogos.org,
			set: { version: sql`${catalogos.version} + 1` }
		});

async function quitar() {
	await db.delete(tipos).where(eq(tipos.id, ID));
	await subirVersion();
}

async function agregar(nombre: string) {
	await quitar();
	await db.insert(tipos).values({
		id: ID,
		org: ORG,
		codigo: CODIGO,
		nombre,
		area: 'Legal',
		plazo: null,
		desde: '2026-01-01',
		vigente: true
	});
	await subirVersion();
}

test.afterAll(() => pool.end());
```

MongoDB (con las copias plegadas que la búsqueda usa):

```ts
const ID = 999_999;
const CODIGO = 'T-999';
const ORG = 'B';

const subirVersion = () =>
	catalogos.updateOne(
		{ _id: ORG },
		[{ $set: { version: { $add: [{ $ifNull: ['$version', VERSION_INICIAL] }, 1] } } }],
		{ upsert: true }
	);

async function quitar() {
	await coleccion.deleteOne({ _id: ID });
	await subirVersion();
}

async function agregar(nombre: string) {
	await quitar();
	await coleccion.insertOne({
		_id: ID,
		org: ORG,
		codigo: CODIGO,
		nombre,
		area: 'Legal',
		plazo: null,
		sinPlazo: true,
		desde: '2026-01-01',
		vigente: true,
		plegado: { codigo: fold(CODIGO), nombre: fold(nombre), area: fold('Legal') }
	});
	await subirVersion();
}

test.afterAll(() => cliente.close());
```

## Tres casos resueltos

**1. Operaciones de custodia → `server`.** Hoy son 40 filas por organización, pero cambian durante el día, la pantalla muestra la suma y «Mis asignaciones». Que sean pocas no cambia la decisión.

```
modo: server
motivo: requiere-totales
filas: 40
bytes: -
cambios: varias veces por hora
permisos-por-fila: no
medicion: -
```

**2. Catálogo de tipos de documento → `client`.** Solo lectura, 120 filas y 18 kB, cambia una vez al mes, toda la organización ve lo mismo, se filtra muchas veces seguidas sobre una consulta base cara y la medición muestra la ventaja. Límites: 500 filas, 100 kB, 10 minutos.

```
modo: client
motivo: ventaja-medida
filas: 120
bytes: 18400
cambios: una vez al mes
permisos-por-fila: no
medicion: 10 cambios de criterio, 2,1 s en server y 0,1 s en client; primera carga +40 ms
```

**3. Catálogo de emisores que crece → `server`.** Hoy son 400 filas y caben, pero suma unas 200 al mes: en pocos meses supera cualquier límite razonable.

```
modo: server
motivo: excede-limites
filas: 400
bytes: 90000
cambios: unas 200 filas nuevas al mes
permisos-por-fila: no
medicion: -
```
