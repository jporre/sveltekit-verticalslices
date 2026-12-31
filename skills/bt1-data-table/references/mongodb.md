# consulta.server.ts con MongoDB

Los nombres de campo salen de la lista `CAMPOS` y los valores van siempre dentro de un operador o de una expresión regular escapada: nada del navegador forma parte de la consulta.

## Datos que la consulta necesita

- **Copia plegada** de cada campo de `TEXTOS` (los que se buscan, se filtran con `text` o buscan entre sus opciones, como `estado`): `plegado.<campo>`, escrita con `fold()` de `@bnexchile/data-table/server` en cada alta y edición.
- **Orden ascendente de un campo anulable**: un campo booleano de apoyo (`sinMonto: monto === null`), para dejar los nulos al final.

Si los documentos no los tienen, cambia el código que los escribe y entrega un script que complete los existentes. No lo ejecutes contra datos de producción: eso lo decide el dueño.

```ts
const TEXTOS = ['numero', 'cliente', 'estado']; // los mismos de consulta.server.ts
const faltantes = { $or: TEXTOS.map((k) => ({ [`plegado.${k}`]: { $exists: false } })) };
for await (const doc of operaciones.find(faltantes)) {
	await operaciones.updateOne(
		{ _id: doc._id },
		{ $set: { plegado: Object.fromEntries(TEXTOS.map((k) => [k, fold(String(doc[k] ?? ''))])) } }
	);
}
```

Índices: uno por cada orden habitual, con la organización primero y `_id` al final (`{ organizacionId: 1, fecha: -1, _id: 1 }`), creado con la intercalación `{ locale: 'es' }` que usan las consultas.

## Plantilla

Si el proyecto ya tiene conexión a la base, úsala en vez de `db`. Si ya tiene funciones que arman la condición o el orden de esta tabla, reutilízalas en vez de escribir otras. Los nombres de campo de la organización y de la sesión son los del proyecto.

Adapta `db`, la colección, `organizacionId` (si se guarda como `ObjectId`, convierte `quien.org`), las listas de campos y el filtro propio. Las claves de `CAMPOS` son las claves de `columnas.ts`.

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
import { civilDay, dayStart, fold } from '@bnexchile/data-table/server';
import { Decimal128, ObjectId, type Document } from 'mongodb';
import { db } from '#lib/server/db.ts';
import { ZONA, columnas, type Operacion } from './columnas.ts';

export type Quien = { org: string; id: string };
export type Alcance = { misAsignaciones: boolean };

const coleccion = db.collection('operaciones');
const CAMPOS = ['numero', 'fecha', 'cliente', 'monto', 'estado'];
const TEXTOS = ['numero', 'cliente', 'estado'];
const ANULABLES: Record<string, string> = { monto: 'sinMonto' };
const DECIMALES: Record<string, number> = { monto: 0 };
const DECIMAL128: string[] = [];
const FECHAS = ['fecha'];
// Las columnas `datetime` conservan la hora; las `date` salen como día civil.
const INSTANTES: string[] = columnas.flatMap((c) => (c.type === 'datetime' ? [c.key] : []));
const BUSCABLES = columnas.flatMap((c) => (c.searchable ? [c.key] : []));
const INTERCALACION = { locale: 'es' };
const OPCIONES_POR_PAGINA = 50;

function campo(key: string): string {
	if (!CAMPOS.includes(key)) throw new Error(`Columna desconocida: ${key}`);
	return key;
}

function plegado(key: string): string {
	if (!TEXTOS.includes(key)) throw new Error(`La columna «${key}» no es de texto`);
	return `plegado.${key}`;
}

const como = (texto: string, inicio = '') => ({
	$regex: inicio + fold(texto).replace(/[\\^$.*+?()[\]{}|]/g, '\\$&')
});

const diaSiguiente = (dia: string) =>
	new Date(Date.parse(`${dia}T00:00:00Z`) + 86_400_000).toISOString().slice(0, 10);

function condicion(f: Filter): Document {
	const x = campo(f.key);
	if (f.op === 'empty') return { [x]: { $eq: null } };
	if (f.op === 'contains') return { [plegado(f.key)]: como(f.value) };
	if (f.op === 'prefix') return { [plegado(f.key)]: como(f.value, '^') };

	if (FECHAS.includes(f.key)) {
		if (f.op === 'in') throw new Error(`Operador no admitido en «${f.key}»`);
		const [min, max] = f.op === 'between' ? f.value : [f.value, f.value];
		const rango: Document = {};
		if (min !== null) rango.$gte = dayStart(String(min), ZONA);
		if (max !== null) rango.$lt = dayStart(diaSiguiente(String(max)), ZONA);
		return { [x]: rango };
	}

	const valor = (v: unknown) =>
		DECIMAL128.includes(f.key) ? Decimal128.fromString(String(v)) : v;
	if (f.op === 'in') return { [x]: { $in: f.value.map(valor) } };
	if (f.op === 'eq') return { [x]: { $eq: valor(f.value) } };
	const [min, max] = f.value;
	const rango: Document = {};
	if (min !== null) rango.$gte = valor(min);
	if (max !== null) rango.$lte = valor(max);
	return { [x]: rango };
}

function filtro(quien: Quien, q: Partial<Criteria<Alcance>> = {}): Document {
	const { scope, search, filters = [] } = q;
	const y: Document[] = [{ organizacionId: { $eq: quien.org } }];
	if (scope?.misAsignaciones) y.push({ responsableId: { $eq: quien.id } });
	if (search && BUSCABLES.length) y.push({ $or: BUSCABLES.map((k) => ({ [plegado(k)]: como(search) })) });
	y.push(...filters.map(condicion));
	return { $and: y };
}

function orden(sort: Sort[]): Record<string, 1 | -1> {
	const pares = sort.flatMap(({ key, dir }): [string, 1 | -1][] => {
		const x = campo(key);
		if (dir === 'desc') return [[x, -1]];
		const apoyo = ANULABLES[key];
		return apoyo
			? [
					[apoyo, 1],
					[x, 1]
				]
			: [[x, 1]];
	});
	return Object.fromEntries([...pares, ['_id', 1]]);
}

function aFila(doc: Document): Operacion {
	const fila: Record<string, unknown> = { id: String(doc._id) };
	for (const k of CAMPOS) {
		const v = doc[k] ?? null;
		fila[k] =
			v instanceof Decimal128
				? Number(v.toString())
				: v instanceof Date
					? INSTANTES.includes(k)
						? v.toISOString()
						: civilDay(v, ZONA)
					: v;
	}
	return fila as Operacion;
}

export async function pagina(
	quien: Quien,
	q: TableQuery<Alcance>
): Promise<PageResult<Operacion>> {
	const docs = await coleccion
		.find(filtro(quien, q), { collation: INTERCALACION })
		.sort(orden(q.sort))
		.skip(q.page.index * q.page.size)
		.limit(q.page.size)
		.toArray();
	return { effectiveMode: 'server', rows: docs.map(aFila), page: q.page };
}

function dividir(a: bigint, b: bigint): bigint {
	const q = ((a < 0n ? -a : a) * 2n + b) / (2n * b);
	return a < 0n ? -q : q;
}

function unidades(decimal: string, escala: number): bigint {
	const [, signo, entero, fraccion = '', exponente = '0'] = decimal.match(
		/^(-?)(\d+)(?:\.(\d+))?(?:[Ee]([+-]\d+))?$/
	)!;
	const cifras = BigInt(signo + entero + fraccion);
	const corrimiento = escala + Number(exponente) - fraccion.length;
	return corrimiento >= 0
		? cifras * 10n ** BigInt(corrimiento)
		: dividir(cifras, 10n ** BigInt(-corrimiento));
}

function texto(n: bigint, escala: number): string {
	const cifras = String(n < 0n ? -n : n).padStart(escala + 1, '0');
	const corte = cifras.length - escala;
	return (n < 0n ? '-' : '') + cifras.slice(0, corte) + (escala ? '.' + cifras.slice(corte) : '');
}

export async function totales(quien: Quien, q: TotalsQuery<Alcance>): Promise<Totals> {
	const grupo: Document = { _id: null, total: { $sum: 1 } };
	for (const { key } of q.measures) {
		const x = `$${campo(key)}`;
		grupo[`suma_${key}`] = { $sum: { $toDecimal: x } };
		grupo[`n_${key}`] = { $sum: { $cond: [{ $isNumber: x }, 1, 0] } };
		grupo[`min_${key}`] = { $min: x };
		grupo[`max_${key}`] = { $max: x };
	}
	const [[fila], scopeTotal] = await Promise.all([
		coleccion
			.aggregate([{ $match: filtro(quien, q) }, { $group: grupo }], { collation: INTERCALACION })
			.toArray(),
		coleccion.countDocuments(filtro(quien, { scope: q.scope }))
	]);
	const summary = Object.fromEntries(
		q.measures.map(({ key, ops }) => {
			const escala = DECIMALES[key];
			const n: number = fila?.[`n_${key}`] ?? 0;
			const leer = (nombre: string) => unidades(String(fila[`${nombre}_${key}`]), escala);
			const valor = (op: string) => {
				if (!n) return null;
				if (op === 'avg') return texto(dividir(leer('suma'), BigInt(n)), escala);
				return texto(leer(op === 'sum' ? 'suma' : op), escala);
			};
			return [key, Object.fromEntries(ops.map((op) => [op, valor(op)]))];
		})
	);
	const filteredTotal: number = fila?.total ?? 0;
	return { filteredTotal, levelTotal: filteredTotal, scopeTotal, summary };
}

export async function opciones(quien: Quien, q: OptionsQuery<Alcance>): Promise<OptionsResult> {
	if (!TEXTOS.includes(q.key)) throw new Error(`Columna sin opciones: ${q.key}`);
	const desde = Number(q.cursor ?? 0);
	if (!Number.isSafeInteger(desde) || desde < 0) throw new Error('Cursor inválido');
	const donde: Document[] = [
		filtro(quien, { ...q, filters: q.filters.filter((f) => f.key !== q.key) }),
		{ [q.key]: { $ne: null } }
	];
	if (q.text) donde.push({ [plegado(q.key)]: como(q.text) });
	const grupos = await coleccion
		.aggregate<{ _id: string; count: number }>(
			[
				{ $match: { $and: donde } },
				{ $group: { _id: `$${q.key}`, count: { $sum: 1 } } },
				{ $sort: { _id: 1 } },
				{ $skip: desde },
				{ $limit: OPCIONES_POR_PAGINA + 1 }
			],
			{ collation: INTERCALACION }
		)
		.toArray();
	return {
		options: grupos
			.slice(0, OPCIONES_POR_PAGINA)
			.map(({ _id, count }) => ({ value: _id, label: _id, count })),
		next: grupos.length > OPCIONES_POR_PAGINA ? String(desde + OPCIONES_POR_PAGINA) : null
	};
}

const aIds = (ids: string[]) =>
	ids.filter((id) => /^[0-9a-f]{24}$/.test(id)).map((id) => new ObjectId(id));

export async function una(quien: Quien, id: string): Promise<Operacion | null> {
	const [_id] = aIds([id]);
	if (!_id) return null;
	const doc = await coleccion.findOne({ $and: [filtro(quien), { _id }] });
	return doc ? aFila(doc) : null;
}

function seleccionadas(quien: Quien, q: SelectionQuery<Alcance>): Document {
	const ids = aIds(q.type === 'ids' ? q.ids : q.except);
	const _id = q.type === 'ids' ? { $in: ids } : { $nin: ids };
	return { $and: [filtro(quien, q), { _id }] };
}

export async function seleccion(
	quien: Quien,
	q: SelectionQuery<Alcance>
): Promise<SelectionResult> {
	const donde = seleccionadas(quien, q);
	if (q.type === 'all') return { count: await coleccion.countDocuments(donde), ids: null };
	const docs = await coleccion
		.find(donde, { projection: { _id: 1 } })
		.sort({ _id: 1 })
		.toArray();
	return { count: docs.length, ids: docs.map((d) => String(d._id)) };
}
```

Ajustes según los documentos:

- Con `_id` en `ObjectId`, la fila es `id: string` y `get_operacion` valida `z.object({ id: z.string() })`.
- Con `_id` numérico o de texto, `aIds` convierte a ese tipo y descarta lo que no calza.
- Montos en `Decimal128`: agrégalos a `DECIMAL128`.
- `FECHAS` son los campos guardados como `Date`. `aFila` entrega una columna `date` como día civil y una `datetime` como instante ISO, con su hora. Si guardan un día civil a medianoche UTC, usa la zona `'UTC'` para ellos en `condicion` y `aFila`. Si el día está guardado como texto `yyyy-MM-dd`, quítalo de `FECHAS`.

## Acción sobre la selección

Solo con el `command` de `remoto.md`. Actualiza también la copia plegada:

```ts
export async function validar(quien: Quien, q: SelectionQuery<Alcance>): Promise<number> {
	const { matchedCount } = await coleccion.updateMany(seleccionadas(quien, q), {
		$set: { estado: 'validada', 'plegado.estado': fold('validada') }
	});
	return matchedCount;
}
```
