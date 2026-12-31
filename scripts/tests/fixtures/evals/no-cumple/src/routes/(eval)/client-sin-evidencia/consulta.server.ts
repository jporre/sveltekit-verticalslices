import { tipos as coleccion } from '../../../motor/base.ts';

export async function pagina(quien, q) {
	const rows = await coleccion
		.find({ org: quien.org })
		.sort({ _id: 1 })
		.skip(q.page.index * q.page.size)
		.limit(q.page.size)
		.toArray();
	return { effectiveMode: 'server', rows, page: q.page };
}
