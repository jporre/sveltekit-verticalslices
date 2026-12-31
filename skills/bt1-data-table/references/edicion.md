# Edición de celda

Solo si el pedido pide corregir valores en la propia tabla. La tabla pone el editor, el teclado, el conflicto y los mensajes: la aplicación no escribe controles propios. El servidor autoriza, comprueba la versión de la fila y registra el cambio.

## Contrato del paquete

| Pieza | Nombre |
| --- | --- |
| Columna editable | `editable: true` o `editable: (fila) => boolean`; `validate: (valor, fila) => mensaje \| undefined`. No se admite en `id` ni `datetime`. |
| Propiedad de la tabla | `edit={editar_operacion}` |
| Esquema del comando | `editSchema(config)` de `@bnexchile/data-table/server` |
| Entrada | `EditCommand`: `id`, `key`, `value`, `version`, `attempt` |
| Salida | `EditResult<Fila>`: `saved` (fila vigente), `conflict` (fila vigente o `null`) o `invalid` (`errors` por campo) |
| Versión | cada fila trae `version` entero, que sube en **toda** escritura |

El servidor, en este orden: (1) busca la fila solo entre las autorizadas; si no está, `conflict` con `row: null`; (2) si `attempt` ya se aplicó, repite su resultado sin aplicar de nuevo; (3) compara `version` y aplica el cambio en una sola operación atómica; (4) vuelve a aplicar `editable` y `validate` (la regla del navegador no protege nada), rechaza decimales en una columna con `digits: 0` y responde `invalid`; (5) sube la versión. Quien solo lee recibe `403` de `requirePermission`; si llegó a editar, la tabla conserva el borrador.

## columnas.ts, data.remote.ts y +page.svelte

El tipo de la fila agrega `version: number`. `version` no es una columna.

```ts
{
	key: 'monto',
	label: 'Monto',
	type: 'currency',
	currency: 'CLP',
	digits: 0,
	nullable: true,
	aggregates: ['sum'],
	editable: (o) => o.estado !== 'validada',
	validate: (valor) =>
		typeof valor === 'number' && valor < 0 ? 'El monto no puede ser negativo.' : undefined
}
```

```ts
export const editar_operacion = command(editSchema(config), async (cambio) => {
	const usuario = await requirePermission('editar:operaciones');
	return consulta.editar({ org: usuario.organizacionId, id: usuario.id }, cambio);
});
```

Agrega `command` al import de `$app/server` y `editSchema` al de `@bnexchile/data-table/server`. En la pantalla, `edit={editar_operacion}`; la tabla actualiza la fila con la respuesta.

Sin `edit`, la tabla no ofrece editar. El servidor siempre rechaza a quien no tiene el permiso. Además, si el proyecto permite que la página conozca los permisos de la sesión (datos de sesión o una función remota), pasa la propiedad solo a quien lo tiene: `edit={permisos.editar ? editar_operacion : undefined}`. Si el proyecto no lo permite, la celda ofrece editar y el comando responde 403; dilo en el informe.

## consulta.server.ts con PostgreSQL

Los nombres de campo de la organización y de la sesión (`organizacionId`, `id`) son los del proyecto, en los dos motores.

La tabla necesita una columna `version integer NOT NULL DEFAULT 1` y un registro de ediciones con `UNIQUE (org, operacion, intento)`. Créalos con la herramienta de migraciones del proyecto, sin ejecutarlos contra producción.

```ts
export const ediciones = pgTable(
	'ediciones',
	{
		id: integer('id').primaryKey().generatedAlwaysAsIdentity(),
		org: text('org').notNull(),
		operacion: integer('operacion').notNull(),
		intento: text('intento').notNull(),
		usuario: text('usuario').notNull(),
		campo: text('campo').notNull(),
		anterior: jsonb('anterior'),
		nuevo: jsonb('nuevo'),
		resultado: jsonb('resultado').notNull(),
		fecha: timestamp('fecha', { withTimezone: true }).notNull().defaultNow()
	},
	(t) => [unique().on(t.org, t.operacion, t.intento)]
);
```

Agrega `version: operaciones.version` a `CAMPOS` (no a `COLUMNAS`): así `pagina` y `una` la entregan. Las claves de `columnas.ts` deben ser los nombres de las propiedades del schema.

```ts
import type { EditCommand, EditResult } from '@bnexchile/data-table';

function motivoRechazo(fila: Operacion, key: string, value: unknown): string | undefined {
	const regla = columnas.find((c) => c.key === key)!;
	if (typeof regla.editable === 'function' && !regla.editable(fila))
		return 'Este registro no admite cambios.';
	if ('digits' in regla && regla.digits === 0 && typeof value === 'number' && !Number.isInteger(value))
		return 'Este campo no admite decimales.';
	return regla.validate?.(value, fila);
}

export async function editar(
	quien: Quien,
	{ id, key, value, version, attempt }: EditCommand
): Promise<EditResult<Operacion>> {
	if (typeof id !== 'number' || !esId(id)) return { status: 'conflict', row: null };
	const fila = await una(quien, id);
	if (!fila) return { status: 'conflict', row: null };
	const previo = async (): Promise<EditResult<Operacion> | undefined> => {
		const [hecha] = await db
			.select({ resultado: ediciones.resultado })
			.from(ediciones)
			.where(
				and(
					eq(ediciones.org, quien.org),
					eq(ediciones.operacion, id),
					eq(ediciones.intento, attempt)
				)
			);
		return hecha && { status: 'saved', row: hecha.resultado as Operacion };
	};
	const repetido = await previo();
	if (repetido) return repetido;

	if (fila.version === version) {
		const motivo = motivoRechazo(fila, key, value);
		if (motivo) return { status: 'invalid', errors: { [key]: motivo } };
		// El cambio y su registro se confirman juntos.
		const row = await db.transaction(async (tx) => {
			const [cambiada] = await tx
				.update(operaciones)
				.set({ [key]: value, version: version + 1 })
				// La versión en la condición: de dos ediciones simultáneas solo entra una.
				.where(
					and(
						eq(operaciones.organizacionId, quien.org),
						eq(operaciones.id, id),
						eq(operaciones.version, version)
					)
				)
				.returning(CAMPOS);
			if (!cambiada) return;
			await tx.insert(ediciones).values({
				org: quien.org,
				operacion: id,
				intento: attempt,
				usuario: quien.id,
				campo: key,
				anterior: fila[key as keyof Operacion],
				nuevo: value,
				resultado: cambiada
			});
			return cambiada;
		});
		if (row) return { status: 'saved', row };
	}
	// Pudo ser este mismo intento, confirmado mientras tanto.
	return (await previo()) ?? { status: 'conflict', row: await una(quien, id) };
}
```

Con columna `timestamp` en la fila, convierte `cambiada` igual que en `pagina`. Si la autorización limita más que la organización, `una` debe aplicar esa misma regla y el `update` también.

## consulta.server.ts con MongoDB

Los documentos necesitan `version`. Si no la tienen, cambia el código que los escribe y entrega un script que complete los existentes (`updateMany({ version: { $exists: false } }, { $set: { version: 1 } })`), sin ejecutarlo contra producción. Índice único en `ediciones`: `{ org: 1, operacion: 1, intento: 1 }`.

En `aFila`, antes de devolver, agrega `fila.version = doc.version;`.

El código va en el mismo `consulta.server.ts` de `mongodb.md`: `db`, `coleccion`, `campo`, `plegado`, `aIds`, `aFila`, `una`, `filtro` y las listas (`TEXTOS`, `FECHAS`, `DECIMAL128`, `ANULABLES`) salen de esa plantilla. En `cambios`, deja solo las ramas que usan las columnas editables: si solo se edita un monto guardado como número, quita las de `DECIMAL128`, `FECHAS` y `TEXTOS`.

```ts
import type { EditCommand, EditResult } from '@bnexchile/data-table';

const ediciones = db.collection('ediciones');

function motivoRechazo(fila: Operacion, key: string, value: unknown): string | undefined {
	const regla = columnas.find((c) => c.key === key)!;
	if (typeof regla.editable === 'function' && !regla.editable(fila))
		return 'Este registro no admite cambios.';
	if ('digits' in regla && regla.digits === 0 && typeof value === 'number' && !Number.isInteger(value))
		return 'Este campo no admite decimales.';
	return regla.validate?.(value, fila);
}

/** El valor como se guarda, con sus copias de apoyo. */
function cambios(key: string, value: EditCommand['value']): Document {
	const x = campo(key);
	const guardado =
		value === null
			? null
			: DECIMAL128.includes(x)
				? Decimal128.fromString(String(value))
				: FECHAS.includes(x)
					? dayStart(String(value), ZONA)
					: value;
	return {
		[x]: guardado,
		...(TEXTOS.includes(x) && { [plegado(x)]: fold(String(value ?? '')) }),
		...(ANULABLES[x] && { [ANULABLES[x]]: value === null })
	};
}

export async function editar(
	quien: Quien,
	{ id, key, value, version, attempt }: EditCommand
): Promise<EditResult<Operacion>> {
	const [_id] = aIds([String(id)]);
	if (!_id) return { status: 'conflict', row: null };
	const fila = await una(quien, String(_id));
	if (!fila) return { status: 'conflict', row: null };
	const clave = { org: { $eq: quien.org }, operacion: { $eq: _id }, intento: { $eq: attempt } };
	const previo = async (): Promise<EditResult<Operacion> | undefined> => {
		const hecha = await ediciones.findOne(clave);
		return hecha ? { status: 'saved', row: hecha.resultado as Operacion } : undefined;
	};
	const repetido = await previo();
	if (repetido) return repetido;

	const propia = [filtro(quien), { _id }];
	if (fila.version === version) {
		const motivo = motivoRechazo(fila, key, value);
		if (motivo) return { status: 'invalid', errors: { [key]: motivo } };
		// La versión en el filtro: de dos ediciones simultáneas solo entra una. `intento` queda en
		// el documento en la misma escritura, para reconocer un reenvío aún sin registro.
		const cambiado = await coleccion.findOneAndUpdate(
			{ $and: [...propia, { version: { $eq: version } }] },
			{ $set: { ...cambios(key, value), intento: attempt }, $inc: { version: 1 } },
			{ returnDocument: 'after' }
		);
		if (cambiado) {
			const row = aFila(cambiado);
			// Sin réplica no hay transacciones: el registro se escribe justo después.
			await ediciones.insertOne({
				org: quien.org,
				operacion: _id,
				intento: attempt,
				usuario: quien.id,
				campo: key,
				anterior: fila[key as keyof Operacion],
				nuevo: value,
				resultado: row,
				fecha: new Date()
			});
			return { status: 'saved', row };
		}
	}
	// Pudo ser este mismo intento, aplicado mientras tanto.
	const vigente = await coleccion.findOne({ $and: propia });
	const row = vigente && aFila(vigente);
	if (vigente?.intento === attempt) return { status: 'saved', row: row! };
	return (await previo()) ?? { status: 'conflict', row };
}
```

Con `_id` numérico o de texto, `aIds` y `operacion` usan ese tipo: reescribe `aIds([String(id)])` y `una(quien, String(_id))` según las firmas de `aIds` y `una` del proyecto.

## Las otras escrituras

Toda escritura sube la versión, también las acciones sobre la selección: en PostgreSQL ``.set({ estado: 'validada', version: sql`${operaciones.version} + 1` })``; en MongoDB agrega `$inc: { version: 1 }` al `updateMany`. Si no, una edición pisa un cambio ajeno.

## Lo que la revisión rechaza

- Un editor hecho a mano (`<input>`, `<form>` o `contenteditable` en la celda) en lugar de `editable` y `edit`.
- Un `command` sin `editSchema`, sin permiso propio o sin organización en la escritura.
- Actualizar sin la versión en la condición, o comparar la versión solo antes de escribir.
- Confiar en `editable` o `validate` del navegador.
