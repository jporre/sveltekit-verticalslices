import { error } from '@sveltejs/kit';
import { query } from '$app/server';
import { z } from 'zod';
import { optionsSchema, tableSchema, totalsSchema } from '@bnexchile/data-table/server';
import { requirePermission } from '#lib/server/auth.ts';
import { columnas } from './columnas.ts';
import * as consulta from './consulta.server.ts';

const config = { columns: columnas, scope: z.object({ misAsignaciones: z.boolean() }) };

async function quien() {
	const usuario = await requirePermission('ver:operaciones');
	return { org: usuario.org, id: usuario.usuario, responsable: usuario.nombre };
}

export const get_sesion = query(async () => {
	const { org, id } = await quien();
	return `${org}:${id}`;
});

export const get_operaciones = query(tableSchema(config), async (q) =>
	consulta.pagina(await quien(), q)
);
export const get_totales = query(totalsSchema(config), async (q) =>
	consulta.totales(await quien(), q)
);
export const get_opciones = query(optionsSchema(config), async (q) =>
	consulta.opciones(await quien(), q)
);
export const get_operacion = query(
	z.object({ id: z.number() }),
	async ({ id }) => (await consulta.una(await quien(), id)) ?? error(404, 'No existe la operación')
);
