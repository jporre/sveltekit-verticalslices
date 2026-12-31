import { command } from '$app/server';
import { exportSchema } from '@bnexchile/data-table/server';
import * as consulta from './consulta.server.ts';
import { columnas } from './columnas.ts';

const config = { columns: columnas };

export const exportar_operaciones = command(exportSchema(config), async (q) =>
	consulta.exportar(q)
);
