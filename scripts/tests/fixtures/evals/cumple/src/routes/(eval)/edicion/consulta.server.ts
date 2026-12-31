import { ediciones } from '../../../motor/base.ts';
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

export async function editar(quien, { id, key, value, version, attempt }) {
	const propia = [filtro(quien), { _id: { $eq: id } }];
	const vigente = await coleccion.findOne({ $and: propia });
	if (!vigente) return { status: 'conflict', row: null };
	const hecha = await ediciones.findOne({ org: { $eq: quien.org }, intento: { $eq: attempt } });
	if (hecha) return { status: 'saved', row: hecha.resultado };
	if (value < 0) return { status: 'invalid', errors: { [key]: 'El monto no puede ser negativo.' } };
	const row = await coleccion.findOneAndUpdate(
		{ $and: [...propia, { version: { $eq: version } }] },
		{ $set: { [key]: value }, $inc: { version: 1 } },
		{ returnDocument: 'after' }
	);
	if (!row) return { status: 'conflict', row: vigente };
	await ediciones.insertOne({ org: quien.org, intento: attempt, resultado: row });
	return { status: 'saved', row };
}
