<!--
bt1-modo
modo: client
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
	import { get_tipos } from './data.remote.ts';
</script>

<DataTable
	id="custodia.tipos"
	columns={columnas}
	query={get_tipos}
	execution={{ mode: 'client', maxRows: 500, maxBytes: 100_000, maxAgeMs: 600_000 }}
/>
