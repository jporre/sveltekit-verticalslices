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
	import { get_operaciones, get_totales } from './data.remote.ts';

	const exporter = (peticion, signal) =>
		fetch('/exportacion/exportar', { method: 'POST', body: JSON.stringify(peticion), signal });
</script>

<DataTable
	id="custodia.operaciones"
	columns={columnas}
	query={get_operaciones}
	totals={get_totales}
	{exporter}
/>
