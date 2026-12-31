# Exportación a Excel

Solo si el pedido pide descargar o exportar. El servidor arma el archivo por flujo, con límite, permiso propio y registro de auditoría. El navegador solo pide el archivo y lo guarda: la tabla trae el diálogo, el avance y los mensajes.

## Contrato del paquete

| Pieza | Nombre |
| --- | --- |
| Propiedad de la tabla | `exporter` (`Exporter<Scope>`: `(request, signal) => Promise<Response>`) |
| Límite | `exportLimit` en la tabla (50 000 por defecto) y `EXPORT_LIMIT` en el servidor, de `@bnexchile/data-table/server` |
| Petición | `ExportRequest`: el alcance de la selección (`type: 'ids'` o `'all'`, con sus criterios), `sort` y `columns` |
| Validación | `exportSchema(config)` |
| Archivo | `xlsxResponse({ filename, count, columns, rows, timeZone })`; `rows` entrega lotes de filas |
| Columna que nunca sale | `exportable: false` |

Respuestas de la ruta: `200` con el archivo; `413` con `{ "error": "limit", "limit": n, "count": n }` si las filas pasan del límite; `403` sin permiso; `400` si la petición no valida. Excel lo escribe el paquete: no instales `xlsx` ni `exceljs`.

## +page.svelte

```ts
import type { Exporter } from '@bnexchile/data-table';

const exporter: Exporter<{ misAsignaciones: boolean }> = (peticion, signal) =>
	fetch('/operaciones/exportar', {
		method: 'POST',
		headers: { 'content-type': 'application/json' },
		body: JSON.stringify(peticion),
		signal
	});
```

y `<DataTable {exporter} …>`. Sin `exporter`, la tabla no ofrece exportar.

El servidor siempre rechaza a quien no tiene el permiso. Además, si el proyecto permite que la página conozca los permisos de la sesión (datos de sesión o una función remota), pasa la propiedad solo a quien lo tiene: `<DataTable exporter={permisos.exportar ? exporter : undefined} …>`. Si el proyecto no lo permite, el botón queda visible y la ruta responde 403; dilo en el informe.

La URL es la de la carpeta de la pantalla (más la ruta base, si el proyecto tiene una). Con `selectable`, la persona puede exportar la selección; sin él, todas las coincidencias. Para un límite menor, pasa `exportLimit` y usa la misma cifra en la ruta.

## exportar/+server.ts

En `src/routes/<feature>/exportar/+server.ts`. La ruta comprueba la sesión y el permiso dentro de su propio código: responde 401 sin sesión y 403 sin permiso. Déjala fuera de la redirección a la página de entrada de `hooks.server.ts`: con una redirección, la tabla descargaría esa página. Si `requirePermission` del proyecto redirige en vez de responder, comprueba antes en la ruta y responde con `error(401)` o `error(403)`. Exportar exige su propio permiso y la organización sale de la sesión.

```ts
import { error } from '@sveltejs/kit';
import { z } from 'zod';
import { EXPORT_LIMIT, exportSchema } from '@bnexchile/data-table/server';
import { requirePermission } from '#lib/server/auth.ts';
import { columnas } from '../columnas.ts';
import * as consulta from '../consulta.server.ts';
import type { RequestHandler } from './$types';

const esquema = exportSchema({
	columns: columnas,
	scope: z.object({ misAsignaciones: z.boolean() })
});

export const POST: RequestHandler = async ({ request }) => {
	const usuario = await requirePermission('exportar:operaciones');
	const peticion = await esquema.safeParseAsync(await request.json().catch(() => null));
	if (!peticion.success) error(400, peticion.error.issues[0].message);
	return consulta.exportar(
		{ org: usuario.organizacionId, id: usuario.id },
		peticion.data,
		EXPORT_LIMIT
	);
};
```

El `config` es el mismo de `data.remote.ts`: si la pantalla no tiene filtros propios, quita `scope`. Un `data.remote.ts` no puede exportar este `config` (solo exporta funciones remotas), por eso se declara aquí.

## Registro de auditoría

Cada exportación que se entrega queda registrada antes de la primera fila: quién, organización, cuándo, criterio (tabla y petición completa) y cantidad. Un intento rechazado por límite no se registra. Si el proyecto ya tiene una tabla o colección para esto, úsala. Si no, créala con la herramienta de migraciones del proyecto:

```ts
export const exportaciones = pgTable('exportaciones', {
	id: integer('id').primaryKey().generatedAlwaysAsIdentity(),
	org: text('org').notNull(),
	usuario: text('usuario').notNull(),
	criterio: jsonb('criterio').notNull(),
	filas: integer('filas').notNull(),
	cuando: timestamp('cuando', { withTimezone: true }).notNull().defaultNow()
});
```

En MongoDB es la colección `exportaciones`, con índice `{ org: 1, _id: 1 }`.

## consulta.server.ts con PostgreSQL

Usa la misma condición que la lectura (`seleccionadas`, que ya aplica organización, filtros, búsqueda y selección). Las filas salen de un cursor, sobre una misma foto de la base, en un grupo de conexiones aparte para que una descarga lenta no detenga las lecturas. Usa `pg`; `connectionString` es la de `db`.

```ts
import type { ExportRequest } from '@bnexchile/data-table';
import { xlsxResponse } from '@bnexchile/data-table/server';
import { drizzle } from 'drizzle-orm/node-postgres';
import pg from 'pg';
import { exportaciones } from '#lib/server/db/schema.ts';

const lectores = new pg.Pool({ connectionString: process.env.DATABASE_URL, max: 4 });
const LOTE = 1000;

// La fecha civil queda como texto (como `Date` se movería de día) y `numeric`, como número.
const AL_LEER: pg.CustomTypesConfig = {
	getTypeParser: (oid, formato) =>
		oid === pg.types.builtins.DATE
			? (valor: string) => valor
			: oid === pg.types.builtins.NUMERIC
				? Number
				: pg.types.getTypeParser(oid, formato)
};

/** Entrega primero cuántas filas hay y después las filas por lotes. */
async function* cursor(donde: SQL, q: ExportRequest<Alcance>, limite: number) {
	const cliente = await lectores.connect();
	try {
		await cliente.query('begin isolation level repeatable read read only');
		const enCliente = drizzle({ client: cliente });
		const [{ total }] = await enCliente
			.select({ total: count() })
			.from(operaciones)
			.where(donde);
		yield total;
		if (total > limite) return;
		// El alias deja cada fila con las claves de `columnas.ts`.
		const consulta = enCliente
			.select(
				Object.fromEntries(q.columns.map((k) => [k, sql`${columna(k)}`.as(k)]))
			)
			.from(operaciones)
			.where(donde)
			.orderBy(...orden(q.sort))
			.toSQL();
		await cliente.query(`declare exportacion no scroll cursor for ${consulta.sql}`, consulta.params);
		for (;;) {
			const { rows } = await cliente.query({ text: `fetch ${LOTE} from exportacion`, types: AL_LEER });
			if (!rows.length) return;
			yield rows as Record<string, unknown>[];
		}
	} finally {
		// Si ni siquiera se puede cerrar la transacción, la conexión no vuelve al grupo.
		await cliente.query('rollback').then(
			() => cliente.release(),
			(error: Error) => cliente.release(error)
		);
	}
}

export async function exportar(
	quien: Quien,
	q: ExportRequest<Alcance>,
	limite: number
): Promise<Response> {
	const filas = cursor(seleccionadas(quien, q), q, limite);
	// Con el primer valor ya pedido, `return()` cierra el cursor aunque nadie lea las filas.
	const total = (await filas.next()).value as number;
	if (total > limite) {
		await filas.return();
		return Response.json({ error: 'limit', limit: limite, count: total }, { status: 413 });
	}
	try {
		await db.insert(exportaciones).values({
			org: quien.org,
			usuario: quien.id,
			criterio: { tabla: 'operaciones', ...q },
			filas: total
		});
	} catch (error) {
		await filas.return();
		throw error;
	}
	return xlsxResponse({
		filename: 'operaciones.xlsx',
		count: total,
		columns: q.columns.map((key) => columnas.find((c) => c.key === key)!),
		rows: filas as AsyncIterable<Record<string, unknown>[]>,
		timeZone: ZONA
	});
}
```

Una columna `timestamp` con `datetime` sale bien: `pg` la entrega como `Date`. Con otro cliente (`postgres`), conserva la estructura y usa su cursor.

## consulta.server.ts con MongoDB

```ts
import type { ExportRequest } from '@bnexchile/data-table';
import { xlsxResponse } from '@bnexchile/data-table/server';
import type { FindCursor } from 'mongodb';

const exportaciones = db.collection('exportaciones');
const LOTE = 1000;

/** Las filas por lotes, desde el cursor del servidor, que se cierra también al cancelar. */
async function* lotes(cursor: FindCursor<Document>) {
	try {
		let lote: Record<string, unknown>[] = [];
		for await (const doc of cursor) {
			lote.push(aFila(doc));
			if (lote.length === LOTE) {
				yield lote;
				lote = [];
			}
		}
		yield lote;
	} finally {
		await cursor.close();
	}
}

export async function exportar(
	quien: Quien,
	q: ExportRequest<Alcance>,
	limite: number
): Promise<Response> {
	const donde = seleccionadas(quien, q);
	const total = await coleccion.countDocuments(donde);
	if (total > limite)
		return Response.json({ error: 'limit', limit: limite, count: total }, { status: 413 });
	await exportaciones.insertOne({
		org: quien.org,
		usuario: quien.id,
		criterio: { tabla: 'operaciones', ...q },
		filas: total,
		cuando: new Date()
	});
	// El tope impide pasar del límite si entran filas después de contar. `limit(0)` no es un tope.
	const cursor = coleccion
		.find(donde, {
			projection: Object.fromEntries(q.columns.map((k) => [campo(k), 1])),
			collation: INTERCALACION
		})
		.sort(orden(q.sort))
		.limit(Math.max(total, 1))
		.batchSize(LOTE);
	return xlsxResponse({
		filename: 'operaciones.xlsx',
		count: total,
		columns: q.columns.map((key) => columnas.find((c) => c.key === key)!),
		rows: lotes(cursor),
		timeZone: ZONA
	});
}
```

## Lo que la revisión rechaza

- `tabla-descarga-sin-autorizacion`: la ruta que entrega el archivo sin `requirePermission` o sin organización en su propio cuerpo.
- Armar el archivo en el navegador (`new Blob`, `text/csv`, `data:application`) con las filas visibles.
- Traer todas las filas a memoria antes de escribir, sin límite o sin registro.
- Una consulta de exportación distinta de la de lectura: perdería filtros u organización.
