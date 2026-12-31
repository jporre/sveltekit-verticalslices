import { defineColumns } from '@bnexchile/data-table';

export const columnas = defineColumns<{ id: number; monto: number | null; estado: string }>([
	{ key: 'monto', label: 'Monto', type: 'number', nullable: true, aggregates: ['sum'] },
	{ key: 'estado', label: 'Estado', groupable: true }
]);
