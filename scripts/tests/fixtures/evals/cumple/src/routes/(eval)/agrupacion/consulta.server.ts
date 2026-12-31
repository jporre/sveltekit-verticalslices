import { and, count, eq, sql } from 'drizzle-orm';
import { db } from '../../../motor/base.ts';
import { operaciones } from '../../../motor/esquema.ts';

const condicion = (quien) => and(eq(operaciones.org, quien.org));

export async function pagina(quien, q) {
	const rows = await db
		.select()
		.from(operaciones)
		.where(condicion(quien))
		.orderBy(operaciones.id)
		.limit(q.page.size)
		.offset(q.page.index * q.page.size);
	return { effectiveMode: 'server', rows, page: q.page };
}

export async function totales(quien) {
	const [fila] = await db
		.select({ total: count(), suma: sql`sum(${operaciones.monto})::text` })
		.from(operaciones)
		.where(condicion(quien));
	return { filteredTotal: fila.total, levelTotal: fila.total, summary: { monto: { sum: fila.suma } } };
}

export async function grupos(quien, q) {
	const col = operaciones[q.group[q.path.length]];
	const abiertos = q.path.map((valor, i) => eq(operaciones[q.group[i]], valor));
	const filas = await db
		.select({ valor: col, total: count(), suma: sql`sum(${operaciones.monto})::text` })
		.from(operaciones)
		.where(and(condicion(quien), ...abiertos))
		.groupBy(col)
		.orderBy(col)
		.limit(q.page.size)
		.offset(q.page.index * q.page.size);
	return {
		groups: filas.map((fila) => ({
			value: fila.valor,
			count: fila.total,
			summary: { monto: { sum: fila.suma } }
		})),
		page: q.page,
		levelTotal: filas.length
	};
}
