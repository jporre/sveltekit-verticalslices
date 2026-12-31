# Variantes de una pantalla

La pantalla base (lista, crear, editar, eliminar) es el ejemplo de `../SKILL.md`. Este archivo trae solo lo que cambia en cada variante. Una pantalla con tabla no sale de aquí: sale del skill `bt1-data-table`, con `@bnexchile/data-table`. Las demás siguen el mismo contrato: dos archivos, guard en la primera línea, zod, SQL-first, `await` dentro de `<Region>`, refresco en la misma respuesta y prueba en navegador.

Los imports de servidor son los del ejemplo base (`#lib/server/auth.ts`, `#lib/server/db/index.ts`, `#lib/server/db/schema.ts`). Sigue las rutas que el repo ya usa.

## 1. Lista con búsqueda y paginación

Solo para una lista simple, sin tabla. PostgreSQL filtra, ordena, pagina y cuenta en una sentencia. La página solo guarda el estado de los filtros.

```ts
const filtro = z.object({
  buscar: z.string().max(100).nullable(),
  estado: z.enum(['activo', 'inactivo']).nullable(),
  pagina: z.number().int().min(1).max(10_000),
})
const POR_PAGINA = 50

export const get_clientes = query(filtro, async ({ buscar, estado, pagina }) => {
  requireUser()
  const donde = and(buscar ? ilike(clientes.nombre, `%${buscar}%`) : undefined, estado ? eq(clientes.estado, estado) : undefined)
  const filas = await db
    .select({ id: clientes.id, nombre: clientes.nombre, estado: clientes.estado, total: db.$count(clientes, donde) })
    .from(clientes)
    .where(donde)
    .orderBy(desc(clientes.creado))
    .limit(POR_PAGINA)
    .offset((pagina - 1) * POR_PAGINA)
  return { filas, total: filas[0]?.total ?? 0, por_pagina: POR_PAGINA }
})
```

`ilike '%texto%'` sobre una tabla que crece necesita un índice GIN de trigramas o búsqueda de texto completo: `sql-first.md`.

```svelte
<script lang="ts">
  import Region from '#lib/components/Region.svelte'
  import { get_clientes } from './data.remote.ts'

  let buscar = $state<string | null>(null)
  let estado = $state<'activo' | 'inactivo' | null>(null)
  let pagina = $state(1)
</script>

<input
  aria-label="Buscar"
  onchange={e => {
    buscar = e.currentTarget.value || null
    pagina = 1
  }}
/>

<Region nombre="clientes">
  {const r = $derived(await get_clientes({ buscar, estado, pagina }))}
  <ul>
    {#each r.filas as c (c.id)}<li>{c.nombre}</li>{:else}<li>Sin resultados</li>{/each}
  </ul>
  <p>{r.total} en total</p>
  <button disabled={pagina <= 1} onclick={() => pagina--}>Anterior</button>
  <button disabled={pagina * r.por_pagina >= r.total} onclick={() => pagina++}>Siguiente</button>
</Region>
```

`onchange`, no `bind:value`: una petición cuando el usuario confirma, no una por tecla. Si los registros van en una tabla, usa el skill `bt1-data-table`.

### Exportar una tabla

`bt1-data-table` genera la exportación cuando el pedido la pide: sigue [`exportacion.md`](../../bt1-data-table/references/exportacion.md). El contrato del paquete es una descarga binaria: la propiedad `exporter` de `<DataTable>` hace un `fetch` a una ruta `+server.ts` propia, no a una remote function. Esa ruta valida con `exportSchema(config)`, exige el permiso de exportar, toma la organización de la sesión, aplica el límite de filas y responde con `xlsxResponse` de `@bnexchile/data-table/server`. La revisión de PR rechaza lo contrario (`tabla-descarga-sin-autorizacion`). No armes el archivo en el navegador.

## 2. Detalle en un diálogo

El detalle es otra query y otra región. Si falla, la lista sigue en pantalla.

```ts
export const get_cliente = query(z.uuid(), async id => {
  const user = requireUser()
  const [cliente] = await db
    .select({ id: clientes.id, nombre: clientes.nombre, notas: clientes.notas })
    .from(clientes)
    .where(and(eq(clientes.id, id), eq(clientes.organizacion_id, user.organizacion_id)))
  if (!cliente) error(404, 'Cliente no encontrado', { code: 'NOT_FOUND' })
  return cliente
})
```

```svelte
<Dialog.Root open={!!viendo} onOpenChange={abierto => !abierto && (viendo = null)}>
  <Dialog.Content>
    {#if viendo}
      <Region nombre="cliente-detalle">
        {const cliente = $derived(await get_cliente(viendo))}
        <Dialog.Header><Dialog.Title>{cliente.nombre}</Dialog.Title></Dialog.Header>
        <p>{cliente.notas}</p>
      </Region>
    {/if}
  </Dialog.Content>
</Dialog.Root>
```

## 3. Indicadores

PostgreSQL calcula todos los indicadores en una pasada, porcentaje incluido. La página pinta números y no hace aritmética.

```ts
export const get_resumen_pedidos = query(z.object({ categoria: z.string().max(60).nullable() }), async ({ categoria }) => {
  requireUser()
  const [resumen] = await db
    .select({
      total: count(),
      abiertos: sql<number>`count(*) filter (where ${pedidos.estado} = 'abierto')`.mapWith(Number),
      abiertos_pct: sql<number>`coalesce(round(100.0 * count(*) filter (where ${pedidos.estado} = 'abierto') / nullif(count(*), 0), 1), 0)`.mapWith(Number),
    })
    .from(pedidos)
    .where(categoria ? eq(pedidos.categoria, categoria) : undefined)
  return resumen
})
```

```svelte
<Region nombre="resumen-pedidos">
  {const r = $derived(await get_resumen_pedidos({ categoria }))}
  <Card.Root><Card.Content>{r.total} pedidos</Card.Content></Card.Root>
  <Card.Root><Card.Content>{r.abiertos} abiertos ({r.abiertos_pct}%)</Card.Content></Card.Root>
</Region>
```

Un tablero con percentiles, ranking, tendencia mensual y lista de detalle en UNA petición: el ejemplo resuelto de `sql-first.md`. Cada bloque que puede fallar por separado va en su región; los indicadores que salen de la misma consulta comparten una.

## 4. Confirmación de una acción destructiva

`AlertDialog`, nunca `confirm()`. El `command` se llama desde el botón de confirmación y su error se captura ahí.

```svelte
<AlertDialog.Root open={!!eliminando} onOpenChange={abierto => !abierto && (eliminando = null)}>
  <AlertDialog.Content>
    <AlertDialog.Header><AlertDialog.Title>¿Eliminar este pedido?</AlertDialog.Title></AlertDialog.Header>
    <AlertDialog.Footer>
      <AlertDialog.Cancel>Cancelar</AlertDialog.Cancel>
      <AlertDialog.Action
        onclick={async () => {
          await delete_pedido(eliminando!).updates(get_pedidos).catch(avisar)
          eliminando = null
        }}>Eliminar</AlertDialog.Action
      >
    </AlertDialog.Footer>
  </AlertDialog.Content>
</AlertDialog.Root>
```

## 5. Escritura en varias tablas

La atomicidad vive DENTRO de una remote function, con `db.transaction`. Nunca dos remote functions encadenadas desde el cliente.

```ts
export const create_pedido = command(pedido_schema, async datos => {
  const user = requireUser()
  const pedido = await db.transaction(async tx => {
    const [p] = await tx.insert(pedidos).values({ cliente_id: datos.cliente_id, usuario_id: user.id }).returning({ id: pedidos.id })
    await tx.insert(pedido_lineas).values(datos.lineas.map(l => ({ ...l, pedido_id: p.id })))
    return p
  })
  await requested(get_pedidos, 5).refreshAll()
  return { id: pedido.id }
})
```

Todo dentro de la transacción usa `tx`. El refresco va después de confirmarla. Para una escritura idempotente, `onConflictDoUpdate` en vez de leer y después insertar.

## 6. Pestañas

Las pestañas van dentro de `+page.svelte`. Una pestaña pasa a su propio componente (`ResumenTab.svelte`, en la carpeta de ruta) solo cuando la página ya no se lee de una pasada. Cada pestaña lleva su región, así la pestaña que falla no afecta a las otras. La pestaña activa es `$state` de la página.

## 7. Datos en tiempo real

`query.live` con un generador asíncrono; la página lo lee igual, con `await` dentro de una región. Usa `.reconnect()`, no `.refresh()`. Antes de elegirlo, comprueba que el adaptador y el proxy mantienen conexiones abiertas (`remote-functions.md`).
