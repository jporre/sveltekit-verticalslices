# consulta.server.ts con PostgreSQL y drizzle

Los valores viajan siempre como parámetros y las columnas salen del mapa `COLUMNAS`. Si el proyecto ya tiene funciones que arman la condición o el orden de esta tabla, reutilízalas en vez de escribir otras. Con `pg` sin drizzle, conserva la estructura y escribe cada fragmento como texto con parámetros `$1`, `$2`; los nombres de columna siguen saliendo de un mapa fijo.

## Migración para buscar sin tildes ni mayúsculas

Si el proyecto no la tiene, créala con su herramienta de migraciones (`drizzle-kit generate --custom`):

```sql
CREATE EXTENSION IF NOT EXISTS unaccent;
--> statement-breakpoint
CREATE OR REPLACE FUNCTION dt_plegar(texto text) RETURNS text
	LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE
	AS $$ BEGIN RETURN lower(public.unaccent('public.unaccent'::regdictionary, texto)); END $$;
```

Para tablas grandes, además: un índice por cada orden habitual que termine en la clave, `(organizacion_id, fecha, id)`, y para la búsqueda `CREATE EXTENSION IF NOT EXISTS pg_trgm` con `CREATE INDEX ... USING gin (dt_plegar(cliente) gin_trgm_ops)`. El orden de los textos sigue la intercalación de la columna; para el orden del español usa `COLLATE "es-x-icu"`.

## Plantilla

Adapta `db`, el schema, `organizacionId`, `COLUMNAS`, `DECIMALES` (un valor por columna con medidas) y la columna del filtro propio. Las claves de `COLUMNAS` son las claves de `columnas.ts`.

```ts
import type {
	Criteria,
	Filter,
	OptionsQuery,
	OptionsResult,
	PageResult,
	SelectionQuery,
	SelectionResult,
	Sort,
	TableQuery,
	Totals,
	TotalsQuery
} from '@bnexchile/data-table';
import { dayStart } from '@bnexchile/data-table/server';
import { and, asc, count, eq, or, sql, type SQL } from 'drizzle-orm';
import type { PgColumn } from 'drizzle-orm/pg-core';
import { db } from '#lib/server/db/index.ts';
import { operaciones } from '#lib/server/db/schema.ts';
import { ZONA, columnas, type Operacion } from './columnas.ts';

export type Quien = { org: string; id: string };
export type Alcance = { misAsignaciones: boolean };

const COLUMNAS = {
	numero: operaciones.numero,
	fecha: operaciones.fecha,
	cliente: operaciones.cliente,
	monto: operaciones.monto,
	estado: operaciones.estado
};
const CAMPOS = { id: operaciones.id, ...COLUMNAS };
const BUSCABLES = columnas.flatMap((c) => (c.searchable ? [c.key] : []));
const DECIMALES: Record<string, number> = { monto: 0 };
const OPCIONES_POR_PAGINA = 50;

function columna(key: string): PgColumn {
	if (!Object.hasOwn(COLUMNAS, key)) throw new Error(`Columna no permitida: ${key}`);
	return COLUMNAS[key as keyof typeof COLUMNAS];
}

function parecido(col: PgColumn, texto: string, parte: 'contiene' | 'empieza'): SQL {
	const literal = sql`regexp_replace(dt_plegar(${texto}), '([\\\\%_])', '\\\\\\1', 'g')`;
	const patron = parte === 'contiene' ? sql`'%' || ${literal} || '%'` : sql`${literal} || '%'`;
	return sql`dt_plegar(${col}) like ${patron}`;
}

function filtro(f: Filter): SQL {
	const col = columna(f.key);
	if (f.op === 'empty') return sql`${col} is null`;
	if (f.op === 'contains') return parecido(col, f.value, 'contiene');
	if (f.op === 'prefix') return parecido(col, f.value, 'empieza');
	if (f.op === 'in') {
		return f.value.length === 1
			? sql`${col} = ${f.value[0]}`
			: sql`${col} = any(${sql.param(f.value)})`;
	}
	const instante = col.columnType.startsWith('PgTimestamp');
	if (f.op === 'eq' && !instante) return sql`${col} = ${f.value}`;
	const [min, max] = f.op === 'between' ? f.value : [f.value, f.value];
	const limite = (valor: unknown, sumar: number) => {
		if (!instante) return col.dataType === 'number' ? sql`${valor}::numeric` : sql`${valor}`;
		const dia = new Date(Date.parse(`${valor}T00:00:00Z`) + sumar * 86_400_000);
		return sql`${dayStart(dia.toISOString().slice(0, 10), ZONA).toISOString()}`;
	};
	return and(
		min === null ? undefined : sql`${col} >= ${limite(min, 0)}`,
		max === null ? undefined : sql`${col} ${sql.raw(instante ? '<' : '<=')} ${limite(max, 1)}`
	)!;
}

function condicion(quien: Quien, q: Partial<Criteria<Alcance>> = {}): SQL {
	const { scope, search, filters = [] } = q;
	return and(
		eq(operaciones.organizacionId, quien.org),
		scope?.misAsignaciones ? eq(operaciones.responsableId, quien.id) : undefined,
		search ? or(...BUSCABLES.map((k) => parecido(columna(k), search, 'contiene'))) : undefined,
		...filters.map(filtro)
	)!;
}

function orden(sort: Sort[]): SQL[] {
	return [
		...sort.map(({ key, dir }) => {
			const col = columna(key);
			if (dir === 'asc') return sql`${col} asc`;
			return col.notNull ? sql`${col} desc` : sql`${col} desc nulls last`;
		}),
		sql`${operaciones.id} asc`
	];
}

export async function pagina(
	quien: Quien,
	q: TableQuery<Alcance>
): Promise<PageResult<Operacion>> {
	const rows = await db
		.select(CAMPOS)
		.from(operaciones)
		.where(condicion(quien, q))
		.orderBy(...orden(q.sort))
		.limit(q.page.size)
		.offset(q.page.index * q.page.size);
	return { effectiveMode: 'server', rows, page: q.page };
}

export async function totales(quien: Quien, q: TotalsQuery<Alcance>): Promise<Totals> {
	const campos: Record<string, SQL> = { total: sql`count(*)` };
	for (const { key, ops } of q.measures) {
		for (const op of ops) {
			const valor = sql`${sql.raw(op)}(${columna(key)})`;
			campos[`${key}.${op}`] = sql`round(${valor}::numeric, ${DECIMALES[key]}::int)::text`;
		}
	}
	const [[fila], [alcance]] = await Promise.all([
		db.select(campos).from(operaciones).where(condicion(quien, q)),
		db
			.select({ total: count() })
			.from(operaciones)
			.where(condicion(quien, { scope: q.scope }))
	]);
	const filteredTotal = Number(fila.total);
	return {
		filteredTotal,
		levelTotal: filteredTotal,
		scopeTotal: alcance.total,
		summary: Object.fromEntries(
			q.measures.map(({ key, ops }) => [
				key,
				Object.fromEntries(ops.map((op) => [op, fila[`${key}.${op}`] as string | null]))
			])
		)
	};
}

export async function opciones(quien: Quien, q: OptionsQuery<Alcance>): Promise<OptionsResult> {
	const col = columna(q.key);
	const desde = Number(q.cursor ?? 0);
	if (!Number.isSafeInteger(desde) || desde < 0) throw new Error('Cursor inválido');
	const filas = await db
		.select({ valor: sql<string>`${col}`, total: count() })
		.from(operaciones)
		.where(
			and(
				condicion(quien, { ...q, filters: q.filters.filter((f) => f.key !== q.key) }),
				sql`${col} is not null`,
				q.text ? parecido(col, q.text, 'contiene') : undefined
			)
		)
		.groupBy(col)
		.orderBy(asc(col))
		.limit(OPCIONES_POR_PAGINA + 1)
		.offset(desde);
	return {
		options: filas
			.slice(0, OPCIONES_POR_PAGINA)
			.map(({ valor, total }) => ({ value: valor, label: valor, count: total })),
		next: filas.length > OPCIONES_POR_PAGINA ? String(desde + OPCIONES_POR_PAGINA) : null
	};
}

const esId = (id: number) => Number.isInteger(id) && id > 0 && id <= 2_147_483_647;

export async function una(quien: Quien, id: number): Promise<Operacion | null> {
	if (!esId(id)) return null;
	const [fila] = await db
		.select(CAMPOS)
		.from(operaciones)
		.where(and(condicion(quien), eq(operaciones.id, id)));
	return fila ?? null;
}

function seleccionadas(quien: Quien, q: SelectionQuery<Alcance>): SQL {
	const ids = (q.type === 'ids' ? q.ids : q.except)
		.filter((id) => /^[1-9]\d*$/.test(id) && esId(Number(id)))
		.map(Number);
	const marcada = sql`${operaciones.id} = any(${sql.param(ids)}::int[])`;
	return and(condicion(quien, q), q.type === 'ids' ? marcada : sql`not (${marcada})`)!;
}

export async function seleccion(
	quien: Quien,
	q: SelectionQuery<Alcance>
): Promise<SelectionResult> {
	const coinciden = seleccionadas(quien, q);
	if (q.type === 'all') {
		const [{ total }] = await db.select({ total: count() }).from(operaciones).where(coinciden);
		return { count: total, ids: null };
	}
	const filas = await db
		.select({ id: operaciones.id })
		.from(operaciones)
		.where(coinciden)
		.orderBy(asc(operaciones.id));
	return { count: filas.length, ids: filas.map((f) => String(f.id)) };
}
```

Ajustes según el esquema:

- Columna `numeric` en drizzle: `mode: 'number'`, o declara `monto: string | null` en la fila.
- Columna `timestamp`: debe ser `withTimezone: true`, y la fila se entrega con `toISOString()` en `pagina` y `una`.
- Clave `uuid` o texto: `id: string` en la fila, sin `esId` ni `Number`, y `::uuid[]` o `::text[]` en `seleccionadas`.
- La organización en otra tabla: une esa tabla en todas las consultas; la condición sigue saliendo de `condicion`.

## Acción sobre la selección

Solo con el `command` de `remoto.md`:

```ts
export async function validar(quien: Quien, q: SelectionQuery<Alcance>): Promise<number> {
	const cambio = await db
		.update(operaciones)
		.set({ estado: 'validada' })
		.where(seleccionadas(quien, q));
	return cambio.rowCount ?? 0;
}
```
