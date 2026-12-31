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
	const total = $derived(resultado.rows.reduce((t, f) => t + f.monto, 0));
</script>

<DataTable id="custodia.operaciones" columns={columnas} query={get_operaciones} />
