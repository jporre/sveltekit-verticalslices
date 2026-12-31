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
	import { columnas } from './columnas.ts';
	import { get_operaciones } from './data.remote.ts';

	let { resultado } = $props();
	const visibles = $derived(
		resultado.rows
			.filter((f) => f.estado === "pendiente")
			.sort((a, b) => a.fecha.localeCompare(b.fecha))
	);
</script>

<DataTable id="custodia.operaciones" columns={columnas} query={get_operaciones} />
