# Reglas de revisión de pantallas con tabla

`scripts/table-rules.sh <dir> [archivos...]` las comprueba. Mira solo los archivos de carpetas de pantalla que importan `@bnexchile/data-table`. Cada hallazgo es BLOCKER. Un ejemplo que se rechaza y uno que se acepta por regla están en `scripts/tests/fixtures/tabla/<regla>/`.

## `tabla-orden-en-navegador`

Busca `.sort`, `.toSorted` y `.filter` sobre las filas de una tabla en modo `server`, en el código que corre en el navegador. No cuenta el `sort` de un cursor de MongoDB (`find(...).sort(...)`): lo resuelve la base.

Es un error porque el código solo tiene una página. El orden o el filtro dan un resultado parcial que parece completo.

```ts
// Mal
const visibles = resultado.rows.filter((f) => f.estado === 'pendiente').sort(porFecha);
```

Corrección: el filtro va en `filters` o `scope` del `DataTable`, el orden en `sort`, y los resuelve la consulta.

```ts
// Bien: consulta.server.ts
const docs = await coleccion.find(filtro(quien, q)).sort(orden(q.sort)).skip(desde).limit(q.page.size).toArray();
```

## `tabla-suma-en-javascript`

Busca `reduce` sobre las filas y acumulaciones con `+=` al recorrerlas.

Es un error porque la suma de una página no es el total de las coincidencias y cambia al paginar. Además, JavaScript redondea los montos decimales.

```svelte
<!-- Mal -->
<p>Total: {resultado.rows.reduce((t, f) => t + f.monto, 0)}</p>
```

Corrección: la columna declara `aggregates`, `get_totales` suma en la base y el `DataTable` recibe `totals={get_totales}`.

## `tabla-descarga-sin-autorizacion`

Busca funciones de `*.remote.ts` y `+server.ts` que exportan o descargan filas sin autorizar o sin limitar por organización, y archivos armados en el navegador (`new Blob`, `text/csv`).

En un `+server.ts` cuenta como descarga la ruta de una carpeta `export*` o `descarg*`, o la que llama `exportar(`, y exige `requirePermission` (o un guard que reciba el permiso): la sesión sola (`quien()`, `requireUser()`) no basta.

Es un error porque cualquiera que llame la función se lleva filas que no puede ver. Un archivo armado en el navegador solo tiene la página y no pasa por el control del servidor.

```ts
// Mal
export const exportar_operaciones = command(exportSchema(config), async (q) => consulta.exportar(q));
```

Corrección: valida con `exportSchema`, autoriza y pasa la organización de la sesión a la consulta.

```ts
// Bien
export const exportar_operaciones = command(exportSchema(config), async (q) => {
	const usuario = await requirePermission('exportar:operaciones');
	return consulta.exportar({ org: usuario.organizacionId, id: usuario.id }, q);
});
```

## `tabla-client-sin-evidencia`

Busca `mode: 'client'` (o `modo: client`) sin la evidencia que pide `bt1-data-table/references/modo.md`: el bloque `bt1-modo` de la pantalla con `motivo: ventaja-medida`, `filas` y `bytes` numéricos, `cambios`, `permisos-por-fila: no`, `medicion` y `decidido`. Una pantalla con `aggregates` no puede ser `client`.

Es un error porque `client` descarga el conjunto completo al navegador. Sin medidas no se sabe si cabe, si se desactualiza o si expone filas tras revocar un permiso.

Corrección: mide y completa el bloque, o usa `server` (quita `execution`).
