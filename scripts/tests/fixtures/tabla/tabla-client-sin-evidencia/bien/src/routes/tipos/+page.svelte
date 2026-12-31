<!--
bt1-modo
modo: client
motivo: ventaja-medida
filas: 120
bytes: 18400
cambios: una vez al mes
permisos-por-fila: no
medicion: 10 cambios de criterio, 2,1 s en server y 0,1 s en client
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
