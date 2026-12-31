import type { TableQuery } from '@bnexchile/data-table';

export async function pagina(quien: Quien, q: TableQuery) {
	const docs = await coleccion
		.find(filtro(quien, q), { collation: { locale: 'es' } })
		.sort(orden(q.sort))
		.skip(q.page.index * q.page.size)
		.limit(q.page.size)
		.toArray();
	const cursor = coleccion.find(filtro(quien, q)).sort({ fecha: -1, _id: 1 });
	const filtros = q.filters.filter((f) => f.key !== 'estado');
	return { rows: docs.map(aFila), cursor, filtros };
}
