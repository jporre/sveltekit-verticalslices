import { command, query } from '$app/server';
import { editSchema, tableSchema, totalsSchema } from '@bnexchile/data-table/server';
import { requirePermission } from '#lib/server/auth.ts';
import { columnas } from './columnas.ts';
import * as consulta from './consulta.server.ts';

const config = { columns: columnas };
const quien = () => requirePermission('ver:operaciones');

export const get_operaciones = query(tableSchema(config), async (q) =>
	consulta.pagina(await quien(), q)
);
export const get_totales = query(totalsSchema(config), async (q) =>
	consulta.totales(await quien(), q)
);
export const editar_operacion = command(editSchema(config), async (cambio) => {
	const usuario = await requirePermission('editar:operaciones');
	return consulta.editar({ org: usuario.org }, cambio);
});
