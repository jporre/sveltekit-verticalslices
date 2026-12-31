import { command } from '$app/server';
import { exportSchema } from '@bnexchile/data-table/server';
import { requirePermission } from '#lib/server/auth.ts';
import * as consulta from './consulta.server.ts';
import { columnas } from './columnas.ts';

const config = { columns: columnas };

export const exportar_operaciones = command(exportSchema(config), async (q) => {
	const usuario = await requirePermission('exportar:operaciones');
	return consulta.exportar({ org: usuario.organizacionId, id: usuario.id }, q);
});
