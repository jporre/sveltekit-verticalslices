import { operaciones as coleccion } from '../../../motor/base.ts';

const filtro = (quien) => ({ $and: [{ org: { $eq: quien.org } }] });

export async function pagina(quien, q) {
	const rows = await coleccion
		.find(filtro(quien))
		.sort({ _id: 1 })
		.skip(q.page.index * q.page.size)
		.limit(q.page.size)
		.toArray();
	return { effectiveMode: 'server', rows, page: q.page };
}

export async function totales(quien) {
	const [fila] = await coleccion
		.aggregate([
			{ $match: filtro(quien) },
			{ $group: { _id: null, total: { $sum: 1 }, suma: { $sum: '$monto' } } }
		])
		.toArray();
	const total = fila?.total ?? 0;
	return { filteredTotal: total, levelTotal: total, summary: { monto: { sum: fila?.suma } } };
}
