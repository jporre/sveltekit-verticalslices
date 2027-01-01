# Columnas

`columnas.ts` vive en la carpeta de la ruta. Lo importan la pantalla y `data.remote.ts`: los esquemas del servidor salen de estas columnas, así que solo pasa lo que aquí se declara.

```ts
import { defineColumns } from '@bnexchile/data-table';

export const ZONA = 'America/Santiago';

export type Operacion = {
	id: number;
	numero: string;
	fecha: string;
	cliente: string;
	monto: number | null;
	estado: string;
};

export const columnas = defineColumns<Operacion>([
	{
		key: 'numero',
		label: 'N.º operación',
		type: 'id',
		searchable: true,
		locked: true,
		action: 'open-aside'
	},
	{ key: 'fecha', label: 'Activación', type: 'date', filter: 'date-range' },
	{ key: 'cliente', label: 'Cliente', searchable: true, filter: 'multi-select' },
	{
		key: 'monto',
		label: 'Monto',
		type: 'currency',
		currency: 'CLP',
		digits: 0,
		filter: 'number-range',
		nullable: true,
		aggregates: ['sum']
	},
	{ key: 'estado', label: 'Estado', filter: 'multi-select' }
]);
```

Toda fila tiene `id` (texto o número), único y estable. Es la clave de selección, de la ficha y del desempate del orden. Con MongoDB y `ObjectId`, `id` es `string`.

`id` es único en toda la tabla, no solo en la página, y se compara como texto: `1` y `"1"` son el mismo. Si las filas vienen de varias bases, esquemas o colecciones (una por país, por ejemplo), dos filas distintas pueden traer el mismo identificador. Compón el `id` en el servidor con su origen: `` id: `${base}:${fila.id}` ``. Los comandos y `detail` reciben ese texto y lo separan. Con un `id` repetido, la tabla no dibuja esa respuesta: muestra una falla en su región y avisa a `onerror` con el código `row_id_repeated`.

## Tipos

| `type` | `filter` admitido | Valor en la fila |
| --- | --- | --- |
| `text` (por defecto), `id` | `text`, `select`, `multi-select` | Texto. `id` conserva los ceros iniciales. |
| `number`, `percent`, `currency` | `number-range` | Número, o decimal como texto para no perder dígitos. `currency` exige `currency`. |
| `date` | `date`, `date-range` | Día civil `yyyy-MM-dd`. |
| `datetime` | `date`, `date-range` | Instante ISO o `Date`. El filtro envía días civiles en la zona del negocio. |
| `boolean` | `boolean` | Booleano. |

## Opciones de una columna

| Opción | Efecto |
| --- | --- |
| `searchable` | Entra en el cuadro de búsqueda. Sin ninguna, no hay cuadro. |
| `sortable: false` | Sin orden. Por defecto se ordena. |
| `nullable` | Agrega la condición «Sin valor» y deja los nulos al final. Decláralo solo donde la base admite nulos. |
| `hidden`, `locked` | Oculta al inicio; no se puede ocultar. |
| `action: 'open-aside'` | El valor es un control que abre la ficha. Requiere el snippet `aside`. |
| `format: (valor, fila) => string` | Texto de la celda cuando el formato por tipo no sirve. Un valor nulo se muestra vacío: para mostrar una raya, `format: (valor) => String(valor ?? '—')`. |
| `options: [{ value, label }]` | Opciones fijas de `select` y `multi-select` (catálogos cerrados). Sin ellas, la tabla las pide con `options`. |
| `match` | Solo con `filter: 'text'`: `contains` (por defecto), `prefix` o `eq`. |
| `digits` | Decimales de una columna numérica. |
| `aggregates` | `sum`, `avg`, `min`, `max` sobre todas las coincidencias. Los calcula el servidor. Una tabla con medidas nunca explora en el navegador. |

El formato usa `locale="es-CL"` y `timeZone="America/Santiago"` salvo que la pantalla pase otros. Pasa `timeZone={ZONA}` para que la celda y el filtro usen la misma zona que el servidor.
