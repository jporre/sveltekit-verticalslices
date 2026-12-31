import { error } from '@sveltejs/kit';
import { EXPORT_LIMIT, exportSchema } from '@bnexchile/data-table/server';
import { requirePermission } from '#lib/server/auth.ts';
import { columnas } from '../columnas.ts';
import * as consulta from '../consulta.server.ts';

const esquema = exportSchema({ columns: columnas });

export const POST = async ({ request }) => {
	const usuario = await requirePermission('exportar:operaciones');
	const peticion = await esquema.safeParseAsync(await request.json().catch(() => null));
	if (!peticion.success) error(400, peticion.error.issues[0].message);
	return consulta.exportar({ org: usuario.org }, peticion.data, EXPORT_LIMIT);
};
