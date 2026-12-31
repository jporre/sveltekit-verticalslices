import type { TotalsQuery } from '@bnexchile/data-table';

export async function totales(quien: Quien, q: TotalsQuery) {
	const grupo = { _id: null, total: { $sum: 1 }, suma_monto: { $sum: '$monto' } };
	const [fila] = await coleccion.aggregate([{ $match: filtro(quien, q) }, { $group: grupo }]).toArray();
	return { filteredTotal: fila?.total ?? 0 };
}
