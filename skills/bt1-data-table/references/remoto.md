# data.remote.ts

Igual para los dos motores: autoriza, valida contra las columnas y llama a `consulta.server.ts`. Solo exporta funciones remotas.

```ts
import { error } from '@sveltejs/kit';
import { query } from '$app/server';
import { z } from 'zod';
import {
	optionsSchema,
	selectionSchema,
	tableSchema,
	totalsSchema
} from '@bnexchile/data-table/server';
import { requirePermission } from '#lib/server/auth.ts';
import { columnas } from './columnas.ts';
import * as consulta from './consulta.server.ts';

const config = { columns: columnas, scope: z.object({ misAsignaciones: z.boolean() }) };

async function quien() {
	const usuario = await requirePermission('ver:operaciones');
	return { org: usuario.organizacionId, id: usuario.id };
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
// El cursor de las opciones es una posición: uno alterado responde 400, no 500.
export const get_opciones = query(
	optionsSchema(config).refine((q) => /^\d{1,9}$/.test(q.cursor ?? '0'), 'Cursor inválido'),
	async (q) => consulta.opciones(await quien(), q)
);
export const get_seleccion = query(selectionSchema(config), async (q) =>
	consulta.seleccion(await quien(), q)
);
export const get_operacion = query(
	z.object({ id: z.number() }),
	async ({ id }) =>
		(await consulta.una(await quien(), id)) ?? error(404, 'No existe la operación')
);
```

Adapta a partir del proyecto:

- `requirePermission` y los campos del usuario (`organizacionId`, `id`): los del repo. `quien()` es el único lugar donde se leen.
- `get_sesion` identifica a quien consulta. La tabla descarta todo lo leído cuando cambia.
- `scope` valida los filtros propios de la pantalla. Sin filtros propios, quita `scope` aquí, `filters` en la pantalla y su condición en la consulta.
- `get_operacion`: con `id` de texto (MongoDB, UUID) usa `z.object({ id: z.string() })`. La tabla agrega `refresh` al argumento: usa `z.object`, no `z.strictObject`.
- Sin selección, quita `get_seleccion`. Sin ficha, `get_operacion`. Sin filtros `select` o `multi-select` sin opciones fijas, `get_opciones`.

No agregues un esquema propio a la petición ni aceptes otros campos: `tableSchema`, `totalsSchema`, `optionsSchema` y `selectionSchema` rechazan columnas, operadores, medidas y tamaños de página no declarados (máximo 100 filas; `maxPageSize` lo cambia).

## Acciones sobre la selección

Solo si el pedido trae una acción. Es un `command` con su propio permiso; recibe el mismo alcance que la tabla entrega en `bulkActions` y vuelve a autorizar. Nunca confíes en la cuenta del navegador.

```ts
export const validar_operaciones = command(selectionSchema(config), async (q) => {
	const usuario = await requirePermission('validar:operaciones');
	return consulta.validar({ org: usuario.organizacionId, id: usuario.id }, q);
});
```

Agrega `command` al import de `$app/server`. No hace falta `requested()`: la pantalla llama a `tabla.refresh()`, que descarta lo leído y lo pide de nuevo. `consulta.validar` está al final de cada referencia de motor.
