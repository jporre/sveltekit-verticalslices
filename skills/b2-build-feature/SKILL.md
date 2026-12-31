---
name: b2-build-feature
# model/allowed-tools omitidos a propósito: hereda los de la sesión
description: 'Construye una pantalla SvelteKit (CRUD, form, dashboard, página de datos) desde una descripción directa ("crear pantalla"), una tarea de Plan (KEY-N) o un issue #N. PR y merge son de b7/b10.'
---

# Build Feature

Una pantalla son DOS archivos en su carpeta de ruta:

- `+page.svelte`: presentación. Runes, regiones aisladas y nada de acceso a datos.
- `data.remote.ts`: seguridad y datos. Guard, validación, SQL y refresco.

El camino: **PostgreSQL arma el resultado → una remote function lo entrega → la página lo lee con `await` dentro de una región**. Un tercer archivo necesita una razón de la tabla de `references/slice-spec.md`. La prueba de navegador (`<feature>.e2e.ts`) va siempre.

**Una pantalla con tabla usa `@bnexchile/data-table` por medio del skill `bt1-data-table`.** Sin excepciones: ni por pocas filas ni por ser de solo lectura. Ese skill agrega `columnas.ts` y `consulta.server.ts`, declara el modo de la tabla con su evidencia y escribe su prueba.

Objetivo: Svelte 5.63+ y SvelteKit 3.7+ (`SK_MAJOR=3`). Un repo en SvelteKit 2 se migra primero, como tarea propia (`npx sv migrate sveltekit-3`); este skill no escribe sintaxis de la versión 2.

**El menor código que funciona.** ¿Hace falta? → ¿lo hace SvelteKit o la plataforma? → ¿una dependencia ya instalada? → ¿una línea? → recién ahí, el mínimo. Sin capas, sin wrappers, sin abstracción de una sola implementación. Disciplina completa: `references/simplicity-ladder.md`.

## Nunca / siempre

| Nunca | Siempre |
| --- | --- |
| `load()`, `+page.server.ts`, `+layout.server.ts` (un `+page.ts` solo con opciones de página, como `prerender`) | `query` en `data.remote.ts`, leída con `await` en la página |
| Form actions (`export const actions`), `use:enhance`, `$app/forms` | `form` remoto: `<form {...f.enhance(...)}>` y `f.fields.campo.as(...)` |
| `onMount` o `$effect` que trae datos; `fetch` a un endpoint propio | `{const x = $derived(await get_x(args))}` dentro de `<Region>` |
| `+server.ts` para consumo interno | Remote function. `+server.ts` solo para webhooks, OAuth, binarios, healthcheck |
| Seguridad en el layout, en el hook o en el botón oculto | Guard en la primera línea de cada remote function |
| Tabla hecha a mano (`<table>`, `Table.Root`, TanStack) o componentes de tabla dentro de la aplicación | `<DataTable>` de `@bnexchile/data-table` (skill `bt1-data-table`) |
| Filtrar, sumar u ordenar filas en JavaScript | La consulta SQL entrega la forma que la pantalla pinta |
| `await` de datos en el `<script>` de la página | `await` dentro de una `<Region nombre="...">`: su error no bota la pantalla |
| Refrescar desde el componente después de escribir | El `command` o `form` refresca en la misma respuesta |
| «Compila» como prueba | `browser-check.sh` en verde: la pantalla se probó en un navegador real |

Tu entrenamiento trae Svelte 4, SvelteKit 2 y React. La tabla de reemplazos (`{@const}`, `use:`, `class:`, `$lib`, `$app/stores`, `on:click`, `export let`, `<slot>`, `{#await}`, `pushState`, `invalidateAll`) está en `references/sintaxis-vigente.md`. Léela antes de escribir el primer `.svelte`.

## La pantalla completa

Este ejemplo es una lista corta sin tabla. Si la pantalla muestra los registros en una tabla, parte de `bt1-data-table`; de aquí solo valen las escrituras, los errores y la autorización.

El flujo de este ejemplo (listar, filtrar, crear, editar, cancelar, eliminar, error controlado y refresco) se probó en un navegador con SvelteKit 3.7.0 y Svelte 5.63.0. Cópialo y cambia los nombres.

`src/routes/pedidos/data.remote.ts`:

```ts
import { command, form, query, requested } from '$app/server'
import { error } from '@sveltejs/kit'
import { and, desc, eq } from 'drizzle-orm'
import { z } from 'zod'
import { requireUser } from '#lib/server/auth.ts'
import { db } from '#lib/server/db/index.ts'
import { pedidos } from '#lib/server/db/schema.ts'

const estados = ['abierto', 'cerrado'] as const

export const get_pedidos = query(z.object({ estado: z.enum(['todos', ...estados]) }), async ({ estado }) => {
  const user = requireUser()
  return db
    .select({ id: pedidos.id, cliente: pedidos.cliente, estado: pedidos.estado })
    .from(pedidos)
    .where(and(eq(pedidos.usuario_id, user.id), estado === 'todos' ? undefined : eq(pedidos.estado, estado)))
    .orderBy(desc(pedidos.creado))
    .limit(200)
})

export const upsert_pedido = form(
  z.object({ id: z.uuid().optional(), cliente: z.string().min(1, 'Cliente requerido').max(120), estado: z.enum(estados) }),
  async ({ id, ...datos }) => {
    const user = requireUser()
    if (id) {
      const filas = await db.update(pedidos).set(datos).where(and(eq(pedidos.id, id), eq(pedidos.usuario_id, user.id))).returning({ id: pedidos.id })
      if (!filas.length) error(404, 'Pedido no encontrado', { code: 'NOT_FOUND' })
    } else {
      await db.insert(pedidos).values({ ...datos, usuario_id: user.id })
    }
    await requested(get_pedidos, 5).refreshAll()
  },
)

export const delete_pedido = command(z.uuid(), async id => {
  const user = requireUser()
  const filas = await db.delete(pedidos).where(and(eq(pedidos.id, id), eq(pedidos.usuario_id, user.id))).returning({ id: pedidos.id })
  if (!filas.length) error(404, 'Pedido no encontrado', { code: 'NOT_FOUND' })
  await requested(get_pedidos, 5).refreshAll()
})
```

`src/routes/pedidos/+page.svelte`:

```svelte
<script lang="ts">
  import { isHttpError } from '@sveltejs/kit'
  import { toast } from 'svelte-sonner'
  import Region from '#lib/components/Region.svelte'
  import { delete_pedido, get_pedidos, upsert_pedido } from './data.remote.ts'

  type Pedido = Awaited<ReturnType<typeof get_pedidos>>[number]

  let estado = $state<'todos' | 'abierto' | 'cerrado'>('todos')
  let editando = $state<Pedido | null>(null)
  const formulario = $derived(editando ? upsert_pedido.for(editando.id) : upsert_pedido)
  const avisar = (e: unknown) => toast.error(isHttpError(e) ? e.body.message : 'No fue posible completar la operación')
</script>

<label>
  Filtro
  <select bind:value={estado}>
    <option>todos</option>
    <option>abierto</option>
    <option>cerrado</option>
  </select>
</label>

<Region nombre="pedidos">
  {const pedidos = $derived(await get_pedidos({ estado }))}
  <ul>
    {#each pedidos as pedido (pedido.id)}
      <li>
        {pedido.cliente} · {pedido.estado}
        <button onclick={() => (editando = pedido)}>Editar</button>
        <button onclick={() => delete_pedido(pedido.id).updates(get_pedidos).catch(avisar)}>Eliminar</button>
      </li>
    {:else}
      <li>Sin pedidos</li>
    {/each}
  </ul>
</Region>

<form
  {...formulario.enhance(async form => {
    try {
      if (await form.submit().updates(get_pedidos)) {
        form.element.reset()
        editando = null
      }
    } catch (e) {
      avisar(e)
    }
  })}
>
  {#each formulario.fields.allIssues() as issue}<p role="alert">{issue.message}</p>{/each}
  <label>Cliente <input {...formulario.fields.cliente.as('text', editando?.cliente)} /></label>
  <label>
    Estado del pedido
    <select {...formulario.fields.estado.as('select', editando?.estado ?? 'abierto')}>
      <option>abierto</option>
      <option>cerrado</option>
    </select>
  </label>
  <button disabled={!!formulario.pending}>{editando ? 'Guardar' : 'Crear'}</button>
  {#if editando}<button type="reset" onclick={() => (editando = null)}>Cancelar</button>{/if}
</form>
```

Lo que este ejemplo decide, y que no se cambia sin una razón:

- **Lectura.** El `await` vive en un declaration tag (`{const ... = $derived(await ...)}`) dentro de `<Region>`. Los filtros son `$state` y viajan como argumentos validados: al cambiar `estado`, la lectura se repite sola. El tipo de la pantalla es el retorno de la query.
- **Refresco.** El cliente pide `.updates(get_pedidos)` y el servidor responde `await requested(get_pedidos, 5).refreshAll()`: un solo viaje, y funciona con cualquier filtro activo. Una query sin argumentos se refresca desde el servidor con `void get_resumen().refresh()`.
- **Edición.** `upsert_pedido.for(editando.id)` crea una instancia por registro y envía ese `id` al handler: no hay input oculto. El valor inicial es el segundo argumento de `.as(tipo, valor)`. Un `select` siempre lleva ese valor inicial.
- **Errores de un envío.** Sin `try/catch`, un error del handler reemplaza la pantalla completa por `+error.svelte`. Con `try/catch`, la pantalla sigue viva y el usuario ve un aviso.
- **Autorización.** Cada consulta y cada escritura filtra por `user.id`. Un `id` que llega del cliente nunca basta.

Variantes (paginación, indicadores, detalle en diálogo, escritura multi-tabla): `references/feature-templates.md`. Campos shadcn (`Select`, `Checkbox`, `Calendar`): `references/forms-recipe.md`.

## Contrato de `data.remote.ts`

1. Única vía de datos de la pantalla. La remote function consulta Drizzle directo, sin capa service.
2. Primera línea de cada función: `requireUser()` o `requirePermission('verbo:sustantivo')`, con `await` si el guard del repo es asíncrono. `command` responde `error(401, ...)`, nunca `redirect`.
3. Todo argumento se valida con zod, con límites (largo, tamaño de lista, paginación). Nunca `'unchecked'`.
4. Autoriza cada recurso contra la sesión dentro de la consulta. `id`, `userId`, `tenantId`, roles y campos ocultos son entrada no confiable.
5. SQL-first: PostgreSQL filtra, ordena, pagina, agrupa y calcula. Sin consultas dentro de un ciclo. Guía: `references/sql-first.md`.
6. Devuelve solo las columnas que la pantalla pinta.
7. Toda escritura refresca sus queries en la misma respuesta, después de confirmar la transacción.
8. Errores: `error(status, 'mensaje para el usuario', { code: 'ESTABLE' })`. Lanzan; no se envuelven en `try/catch` ni se retornan.
9. El nombre es el identificador en la telemetría: `verbo_sustantivo` en snake_case, único y descriptivo (`get_pedidos_por_estado`, no `get_data`). Cada llamada es un span con ese nombre.
10. Solo exporta remote functions y tipos (`export type`). Un schema que el cliente necesita vive en `schemas.ts`.

Reglas completas (caché, single-flight, `query.batch`, `query.live`, producción): `references/remote-functions.md`.

## Contrato de `+page.svelte`

1. Solo presentación: markup, `$state` de interfaz y llamadas a `./data.remote.ts`. Sin `fetch`, sin SQL, sin reglas de negocio.
2. Cada bloque de datos va en su `<Region nombre="...">`. Una región que falla muestra su aviso con identificador de error y botón de reintento; el resto de la pantalla sigue funcionando. Detalle y telemetría: `references/regiones-y-telemetria.md`.
3. `$derived` para lo calculado, `$state` para lo editable. `$effect` es la salida de emergencia: nunca trae datos ni copia un estado en otro.
4. Los errores de un `command` o de un envío se capturan en el handler del evento. Un boundary no captura errores de event handlers.
5. Filtro, pestaña, página y selección son `$state` de la página y viajan como argumentos de la query. No se sincronizan con la URL: nada de `page.url.searchParams`, `goto('?filtro=…')` ni `$effect` que copie estado a la dirección.
6. Una pantalla con tabla, o que lista, filtra o exporta registros en una, usa `@bnexchile/data-table` por medio del skill `bt1-data-table`. No armes la tabla a mano. Si la skill no genera lo que se pide (kanban, agrupación, edición en celda), dilo: no lo simules.

## Colocation

La carpeta de ruta ES la carpeta del feature: `src/routes/<feature>/` contiene página, remote functions, componentes y pruebas. `src/lib/` es solo para lo que usan 3 o más features (shadcn, db, auth, `Region.svelte`). Ningún `*.remote.ts` bajo `src/lib/`. Sin comentarios en `src/`: el porqué va en la documentación del feature. Si el `CLAUDE.md` del repo define otro layout dentro de la carpeta (`server/`, `ui/`), sigue ese. Spec canónica: `references/slice-spec.md`.

## Enfoque CodeMode

Una operación de varios pasos es UN script que corre de una vez y termina en UNA línea legible por máquina. Nunca un ciclo de tool calls con capturas en el contexto.

| Necesidad | Un comando | Última línea |
| --- | --- | --- |
| Explorar código | `codegraph explore "<símbolos o pregunta>"` | fuente y llamadores |
| Documentación vigente de Svelte | `npx -y @sveltejs/mcp get-documentation 'kit/remote-functions,svelte/svelte-boundary'` | el texto |
| Revisar un `.svelte` | `npx -y @sveltejs/mcp svelte-autofixer <archivo> --async --svelte-version <versión instalada>` | `issues: []` |
| Conformidad del slice | `bash "$PLUGIN_ROOT/skills/b2-build-feature/scripts/check-slice.sh"` | `SLICE_CHECK ok` |
| Tipos, lint y tests del cambio | `bash "$PLUGIN_ROOT/scripts/local-ci.sh" . cambio` | `LOCAL_CI=pass ...` |
| Prueba en navegador | `bash "$PLUGIN_ROOT/scripts/browser-check.sh" .` | `BROWSER_CHECK=pass ...` |

La prueba en navegador es código: se escribe el flujo completo en `<feature>.e2e.ts` y se corre una vez. No se navega paso a paso con herramientas de clic y captura.

## Fases

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root" 2>/dev/null || ls -d "$HOME"/.claude/plugins/marketplaces/b-pipeline* 2>/dev/null | head -1)"
```

### 0. Rama

Nunca sobre la rama por defecto. En el carril de b7/b10 el worktree ya existe: salta esta fase.

```bash
. "$PLUGIN_ROOT/scripts/lib.sh"; git checkout -b "$(bp_branch_name feat <KEY-N|issue> <slug>)"
```

Un worktree se crea con `b1-add-worktree`; un `git worktree add` directo lo bloquea el hook del plugin.

### 1. Aclarar

- Entrada por tarea: Plan (`get_issue_by_number`) o GitHub (`gh issue view <N> --json number,title,body,comments`). Las decisiones viven en los comentarios.
- Explora barato: `codegraph explore` primero; sin índice, `rg -l` y `Read` con `offset/limit`. Nunca vuelques un archivo de más de 200 líneas al contexto.
- Si el pedido ya dice entidad, operaciones y pantallas, pasa a la fase 2. Si no, una o dos preguntas: qué entidad y qué operaciones.
- Si el plan modifica un símbolo existente (un helper de `#lib`, un `*.remote.ts` con consumidores, `schema.ts`): lista los archivos afectados antes de escribir (`codegraph_impact` o `rg -l '<símbolo>' src`). Un archivo fuera del feature entra al plan de forma explícita o se dice en el reporte.

### 2. Construir

1. **Forma de los datos.** Anota qué muestra la pantalla: columnas, indicadores, detalle. Esa forma es el retorno de la query. Si la tabla no existe, crea el schema Drizzle con sus constraints e índices. Si la pantalla tiene tabla, carga ahora `Skill b-pipeline:bt1-data-table` y sigue sus pasos para los puntos 2 a 4: elige el modo (`server` por defecto) y déjalo escrito con su evidencia en el bloque `bt1-modo` de `+page.svelte`.
2. **`data.remote.ts`.** Antes de crear una función, busca una igual y extiéndela: `rg -n 'export const \w*<entidad>' src/routes --glob '*.remote.ts'`. Una función sirve a todas las pantallas que la necesitan.
3. **`+page.svelte`.** Una `<Region>` por bloque de datos. Si el repo no tiene `src/lib/components/Region.svelte`: `bash "$PLUGIN_ROOT/scripts/browser-check.sh" . --crear` lo copia junto con la configuración de Playwright.
4. **`<feature>.e2e.ts`.** El flujo completo de la pantalla: carga sana, cada operación, y sin sesión no hay datos. Plantilla: `references/prueba-navegador.md`.
5. **Página protegida.** El guard de página vive en `hooks.server.ts` y compara `event.route.id`. Si la ruta nueva no queda cubierta, agrégala ahí.

Pantallas múltiples: una a la vez, cada una probada en el navegador antes de empezar la siguiente (`references/complex-features.md`).

### 3. Verificar

1. Mientras editas: `svelte-autofixer` sobre cada `.svelte` tocado y los tests de los archivos tocados.
2. `check-slice.sh` termina en `SLICE_CHECK ok`. Cada `VIOLATION` se corrige.
3. Con todo en commit: `local-ci.sh . cambio`, una vez. Guarda la línea `LOCAL_CI=...`.
4. **Siempre**: `browser-check.sh .` termina en `BROWSER_CHECK=pass`. Guarda la línea. Excepción única: en un carril de b10 la corre el coordinador con tu `.e2e.ts` (`../b7-issue-to-pr/references/carril.md`).

Las dos líneas van en el cuerpo del PR. El reporte dice qué se probó.

### 4. Terminar

1. Documentación del feature solo si hay un porqué que el código no explica (`README.md` en la carpeta).
2. Commit con `Skill b-pipeline:b3-git-commit` (con `KEY-N` cada mensaje empieza con `KEY-N `; con `#N` agrega `Refs #N`).
3. Reporte: qué se construyó y las dos líneas de verificación. El PR lo abre `b4-pull-request`.

## Referencias

| Situación | Leer |
| --- | --- |
| Sintaxis que tu entrenamiento trae vieja | `references/sintaxis-vigente.md` |
| Caché, refresco, auth, `query.batch`, `query.live`, producción | `references/remote-functions.md` |
| Regiones, errores con identificador, spans, hooks | `references/regiones-y-telemetria.md` |
| Escribir y correr la prueba de navegador | `references/prueba-navegador.md` |
| Paginación, indicadores, detalle, transacción multi-tabla | `references/feature-templates.md` |
| Formulario con campos shadcn | `references/forms-recipe.md` |
| Agregados, ranking, búsqueda, JSONB, índices, `EXPLAIN` | `references/sql-first.md` |
| Dónde va un archivo | `references/slice-spec.md` |
| Componente shadcn para cada patrón, tokens | `references/shadcn-ui.md` |
| Feature de 4 o más pantallas | `references/complex-features.md` |
| Tentación de agregar una capa o una dependencia | `references/simplicity-ladder.md` |
| Toda pantalla con tabla: listado, filtros, totales, export | skill `bt1-data-table` |
| Permisos por operación | `../b6-pr-review/references/security-checklist.md` |
