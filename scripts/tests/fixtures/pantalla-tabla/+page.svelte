<!--
bt1-modo
modo: server
motivo: requiere-totales
filas: -
bytes: -
cambios: -
permisos-por-fila: no
medicion: -
decidido: 2026-12-31
-->
<script lang="ts">
	import { DataTable } from '@bnexchile/data-table';
	import Region from '#lib/components/Region.svelte';
	import { ZONA, columnas } from './columnas.ts';
	import {
		get_opciones,
		get_operacion,
		get_operaciones,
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
		title="Operaciones de custodia"
		columns={columnas}
		timeZone={ZONA}
		query={get_operaciones}
		totals={get_totales}
		options={get_opciones}
		detail={get_operacion}
		filters={{ misAsignaciones }}
		sort={[{ key: 'fecha', dir: 'desc' }]}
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
