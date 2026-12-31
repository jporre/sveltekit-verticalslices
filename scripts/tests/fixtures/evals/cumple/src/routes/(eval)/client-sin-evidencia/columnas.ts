import { defineColumns } from '@bnexchile/data-table';

export const columnas = defineColumns<{ id: number; codigo: string }>([
	{ key: 'codigo', label: 'Código', type: 'id', searchable: true }
]);
