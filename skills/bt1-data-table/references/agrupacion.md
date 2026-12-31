# Agrupación

Solo si el pedido pide agrupar filas (por estado, por cliente, «con subtotales»). Los grupos, sus conteos y sus subtotales los calcula la base. La tabla nunca agrupa en el navegador.

## Contrato del paquete

| Pieza | Nombre |
| --- | --- |
| Columna que se puede agrupar | `groupable: true` en `columnas.ts`. No se admite en `datetime`. |
| Propiedad de la tabla | `groups={get_grupos}` |
| Esquema de la función remota | `groupsSchema(config)` de `@bnexchile/data-table/server` |
| Entrada y salida | `GroupsQuery` (`group`, `path`, `sort`, `page`, `measures` y los criterios) y `GroupsResult` (`groups`, `page`, `levelTotal`) |
| Un grupo | `Group`: `value` (`GroupKey`, `null` reúne las filas sin valor), `count`, `summary` |

El nivel pedido es `group[path.length]`. Las filas de un grupo abierto las pide la misma `query` de la tabla, con `group` y el `path` completo: la consulta de página también aplica `path`. `levelTotal` es la cantidad de grupos del nivel, no de filas. Los grupos se ordenan por el valor de su columna (ascendente, salvo que `sort` la nombre en `desc`) y el grupo sin valor va al final.

La pantalla no abre agrupada: la persona agrupa con el botón «Agrupar» y la tabla recuerda su elección en el navegador. `DataTable` no tiene propiedad para una agrupación inicial. Si el pedido la exige, dilo en el informe.

## columnas.ts, data.remote.ts y +page.svelte

```ts
{ key: 'estado', label: 'Estado', filter: 'multi-select', groupable: true }
```

```ts
export const get_grupos = query(groupsSchema(config), async (q) =>
	consulta.grupos(await quien(), q)
);
```

Agrega `groupsSchema` al import de `@bnexchile/data-table/server`. En la pantalla, importa `get_grupos` y pásalo como `groups={get_grupos}`.

## consulta.server.ts: común a los dos motores

Cada grupo abierto es un filtro más, sumado a los que ya autorizan y filtran:

```ts
function dentro<Q extends Criteria<Alcance> & { group: string[]; path: GroupKey[] }>(q: Q): Q {
	return {
		...q,
		filters: [
			...q.filters,
			...q.path.map((value, i): Filter =>
				value === null
					? { key: q.group[i], op: 'empty' }
					: { key: q.group[i], op: 'eq', value }
			)
		]
	};
}
```

Agrega `GroupKey`, `GroupsQuery` y `GroupsResult` al import de tipos, y en `pagina` cambia `q` por `dentro(q)` al armar la condición (`condicion(quien, dentro(q))` en PostgreSQL, `filtro(quien, dentro(q))` en MongoDB). La organización sigue saliendo de la sesión: `path` solo agrega condiciones sobre columnas declaradas.

## PostgreSQL

Saca las medidas de `totales` a dos funciones y úsalas en `totales` y en `grupos`, para que el total y los subtotales se calculen igual. Agrega `Measure` y `Summary` al import de tipos.

```ts
type Medidas = { key: string; ops: Measure[] }[];

function medidas(pedidas: Medidas): Record<string, SQL> {
	const campos: Record<string, SQL> = {};
	for (const { key, ops } of pedidas) {
		for (const op of ops) {
			const valor = sql`${sql.raw(op)}(${columna(key)})`;
			campos[`${key}.${op}`] = sql`round(${valor}::numeric, ${DECIMALES[key]}::int)::text`;
		}
	}
	return campos;
}

const resumen = (fila: Record<string, unknown>, pedidas: Medidas): Summary =>
	Object.fromEntries(
		pedidas.map(({ key, ops }) => [
			key,
			Object.fromEntries(ops.map((op) => [op, fila[`${key}.${op}`] as string | null]))
		])
	);

export async function grupos(quien: Quien, q: GroupsQuery<Alcance>): Promise<GroupsResult> {
	const nivel = q.group[q.path.length];
	const col = columna(nivel);
	const donde = condicion(quien, dentro(q));
	const desc = q.sort.some((s) => s.key === nivel && s.dir === 'desc');
	const filas = await db
		.select({
			valor: sql<GroupKey>`${col}`.mapWith(col),
			total: count(),
			// Se cuenta después de agrupar y antes de paginar: son los grupos del nivel.
			grupos: sql<number>`count(*) over ()`.mapWith(Number),
			...medidas(q.measures)
		})
		.from(operaciones)
		.where(donde)
		.groupBy(col)
		.orderBy(desc ? sql`${col} desc nulls last` : asc(col))
		.limit(q.page.size)
		.offset(q.page.index * q.page.size);
	let levelTotal = filas[0]?.grupos ?? 0;
	// Una página fuera de rango no trae filas que informen cuántos grupos hay.
	if (!filas.length && q.page.index) {
		const niveles = db
			.select({ uno: sql`1`.as('uno') })
			.from(operaciones)
			.where(donde)
			.groupBy(col)
			.as('niveles');
		levelTotal = (await db.select({ total: count() }).from(niveles))[0].total;
	}
	return {
		groups: filas.map((fila) => ({
			value: fila.valor as GroupKey,
			count: fila.total,
			summary: resumen(fila, q.measures)
		})),
		page: q.page,
		levelTotal
	};
}
```

En `totales`, las dos primeras partes quedan así: ``const campos = { total: sql`count(*)`, ...medidas(q.measures) };`` y `summary: resumen(fila, q.measures)`.

Una columna `date` guardada como `timestamp` se agrupa por su día civil: usa ``sql`(${col} at time zone ${ZONA})::date::text` `` como expresión del grupo, o no la declares `groupable`.

## MongoDB

Saca de `totales` la parte que acumula y la que formatea, y úsalas en `totales` y en `grupos`. Los montos siguen exactos. Agrega `Measure` y `Summary` al import de tipos.

```ts
type Medidas = { key: string; ops: Measure[] }[];

function acumular(pedidas: Medidas): Document {
	const grupo: Document = { total: { $sum: 1 } };
	for (const { key } of pedidas) {
		const x = `$${campo(key)}`;
		grupo[`suma_${key}`] = { $sum: { $toDecimal: x } };
		grupo[`n_${key}`] = { $sum: { $cond: [{ $isNumber: x }, 1, 0] } };
		grupo[`min_${key}`] = { $min: x };
		grupo[`max_${key}`] = { $max: x };
	}
	return grupo;
}

function resumen(fila: Document | undefined, pedidas: Medidas): Summary {
	return Object.fromEntries(
		pedidas.map(({ key, ops }) => {
			const escala = DECIMALES[key];
			const n: number = fila?.[`n_${key}`] ?? 0;
			const leer = (nombre: string) => unidades(String(fila![`${nombre}_${key}`]), escala);
			const valor = (op: string) => {
				if (!n) return null;
				if (op === 'avg') return texto(dividir(leer('suma'), BigInt(n)), escala);
				return texto(leer(op === 'sum' ? 'suma' : op), escala);
			};
			return [key, Object.fromEntries(ops.map((op) => [op, valor(op)]))];
		})
	);
}

export async function grupos(quien: Quien, q: GroupsQuery<Alcance>): Promise<GroupsResult> {
	const nivel = campo(q.group[q.path.length]);
	const sentido = q.sort.some((s) => s.key === nivel && s.dir === 'desc') ? -1 : 1;
	// Una fecha se agrupa por su día civil, no por el instante guardado.
	const clave = FECHAS.includes(nivel)
		? { $dateToString: { format: '%Y-%m-%d', date: `$${nivel}`, timezone: ZONA } }
		: `$${nivel}`;
	const [r] = await coleccion
		.aggregate(
			[
				{ $match: filtro(quien, dentro(q)) },
				{ $group: { _id: clave, ...acumular(q.measures) } },
				// El grupo sin valor va al final en ambos sentidos.
				{ $set: { sinValor: { $eq: ['$_id', null] } } },
				{
					$facet: {
						pagina: [
							{ $sort: { sinValor: 1, _id: sentido } },
							{ $skip: q.page.index * q.page.size },
							{ $limit: q.page.size }
						],
						nivel: [{ $count: 'grupos' }]
					}
				}
			],
			{ collation: INTERCALACION }
		)
		.toArray();
	return {
		groups: (r.pagina as Document[]).map((g) => ({
			value: (g._id instanceof Decimal128 ? Number(g._id.toString()) : g._id) as GroupKey,
			count: g.total as number,
			summary: resumen(g, q.measures)
		})),
		page: q.page,
		levelTotal: r.nivel[0]?.grupos ?? 0
	};
}
```

En `totales`, el `$group` queda `{ _id: null, ...acumular(q.measures) }` y `summary` es `resumen(fila, q.measures)`.

## Lo que la revisión rechaza

- `tabla-suma-en-javascript`: subtotales con `reduce`, `+=` o un bucle sobre las filas. La base los calcula.
- `tabla-orden-en-navegador`: ordenar grupos o filas con `sort()` en la pantalla.
- `Object.groupBy`, `Map.groupBy` o un agrupado propio en JavaScript.
- Agrupar sin organización: `grupos` usa la misma condición que `pagina`.
