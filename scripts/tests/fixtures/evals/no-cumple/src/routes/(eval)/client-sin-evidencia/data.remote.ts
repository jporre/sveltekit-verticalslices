import { query } from '$app/server';
import { tableSchema } from '@bnexchile/data-table/server';
import { requirePermission } from '#lib/server/auth.ts';
import { columnas } from './columnas.ts';
import * as consulta from './consulta.server.ts';

export const get_tipos = query(tableSchema({ columns: columnas }), async (q) =>
	consulta.pagina(await requirePermission('ver:tipos'), q)
);
