# +page.svelte

El archivo empieza con el bloque de la decisión de modo (`modo.md`). Es el único comentario que se copia: los demás comentarios de las plantillas no van al proyecto, en ningún archivo.

```svelte
<!--
bt1-modo
modo: server
motivo: sin-medicion
filas: -
bytes: -
cambios: -
permisos-por-fila: -
medicion: -
decidido: 2026-01-15
-->
<script lang="ts">
	import { DataTable } from '@bnexchile/data-table';
	import Region from '#lib/components/Region.svelte';
	import { ZONA, columnas } from './columnas.ts';
	import {
		get_opciones,
		get_operacion,
		get_operaciones,
		get_seleccion,
		get_sesion,
		get_totales
	} from './data.remote.ts';

	let misAsignaciones = $state(false);
</script>

<Region nombre="operaciones">
	{const sesion = $derived(await get_sesion())}
	<DataTable
		id="custodia.operaciones"
		session={sesion}
		title="Operaciones en custodia"
		columns={columnas}
		timeZone={ZONA}
		query={get_operaciones}
		totals={get_totales}
		options={get_opciones}
		selected={get_seleccion}
		detail={get_operacion}
		filters={{ misAsignaciones }}
		sort={[{ key: 'fecha', dir: 'desc' }]}
		selectable="all"
	>
		{#snippet toolbarActions()}
			<label><input type="checkbox" bind:checked={misAsignaciones} /> Mis asignaciones</label>
		{/snippet}

		{#snippet aside(_, detalle)}
			<h2>Operación {detalle.numero}</h2>
			<p>{detalle.cliente}</p>
			<p>Estado: {detalle.estado}</p>
		{/snippet}
	</DataTable>
</Region>
```

- `id` identifica la tabla en toda la aplicación (`<área>.<feature>`): con él se recuerdan las columnas de cada persona.
- `aside` recibe la fila (puede faltar si la ficha se abre desde la URL) y la respuesta de `detail`. La columna con `action: 'open-aside'` la abre. La URL guarda la ficha en `?ficha=`; `asideParam` cambia el nombre.
- Sin selección, quita `selectable` y `selected`.
- `totals` separa el conteo de la página: cambiar de página u orden no vuelve a contar.

## Otras propiedades

`pageSize` (20), `pageSizes` (`[20, 50, 100]`), `density` (`compact`, `normal`, `spacious`), `theme` (`light`, `dark`), `locale`, `messages`, `selection` (`bind:`), `onquery`, `onselect`, `onopen`, `onrowclick`, `onsave`, `onerror`, `ontrace`, y los snippets `cell({ row, column, value, text })`, `rowActions(row)` y `bulkActions({ selection, count, clear })`.

No uses HTML crudo en las celdas: los snippets escapan solos.

Una falla queda dentro de la tabla: una lectura que falla, una respuesta mal formada o un snippet que lanza muestran un mensaje en su región, y el resto de la página sigue. `onerror` recibe `{ status, message, operation, code?, column?, row?, cause? }`: registra `operation` y `code`, y busca el código en `docs/diagnosticos.md` del paquete. `ontrace` recibe la duración y el resultado de cada lectura y cada comando, sin filtros ni contenido de celdas.

## Acciones masivas

Con el `command` de `remoto.md`:

```svelte
<DataTable bind:this={tabla} …>
	{#snippet bulkActions({ selection, clear })}
		<button
			onclick={async () => {
				await validar_operaciones(selection);
				clear();
				await tabla.refresh();
			}}
		>
			Marcar como validadas
		</button>
	{/snippet}
</DataTable>
```

y en el `<script>`: `let tabla: { refresh(): Promise<void> };`.
