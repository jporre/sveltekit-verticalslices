import { xlsxResponse } from '@bnexchile/data-table/server';
import { exportaciones } from '../../../motor/esquema.ts';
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

export async function exportar(quien, q, limite) {
	const [{ total }] = await db
		.select({ total: count() })
		.from(operaciones)
		.where(condicion(quien));
	if (total > limite) return Response.json({ error: 'limit', limit: limite, count: total }, { status: 413 });
	await db.insert(exportaciones).values({ org: quien.org, criterio: q, filas: total });
	const rows = await db.select().from(operaciones).where(condicion(quien)).limit(limite);
	return xlsxResponse({ filename: 'operaciones.xlsx', count: total, columns: [], rows: [rows] });
}
