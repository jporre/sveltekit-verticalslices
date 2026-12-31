import { defineColumns } from '@bnexchile/data-table';

export const columnas = defineColumns<{ id: number; monto: number | null; estado: string }>([
	{ key: 'monto', label: 'Monto', type: 'number', nullable: true, aggregates: ['sum'], editable: true },
	{ key: 'estado', label: 'Estado' }
]);
