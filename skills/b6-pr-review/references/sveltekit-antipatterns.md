# Anti-patrones SvelteKit: qué reemplaza a cada uno

Misma numeración que la lista del Área 4 de `SKILL.md`. La tabla completa de sintaxis vieja contra vigente está en `../../b2-build-feature/references/sintaxis-vigente.md`; el ejemplo de una pantalla correcta, en `../../b2-build-feature/SKILL.md`.

## Datos y formularios

**1. `load()`**

```ts
// MAL: +page.server.ts
export const load = async ({ locals }) => ({ pedidos: await db.select().from(pedidos) })
```

```svelte
<!-- BIEN: data.remote.ts exporta get_pedidos; la página lee dentro de una región -->
<Region nombre="pedidos">
  {const pedidos = $derived(await get_pedidos({ estado }))}
  …
</Region>
```

**2. Form actions**

```svelte
<!-- MAL -->
<form method="POST" action="?/crear" use:enhance>
  <input name="cliente" />
</form>

<!-- BIEN: form remoto -->
<form {...upsert_pedido.enhance(async form => { try { await form.submit().updates(get_pedidos) } catch (e) { avisar(e) } })}>
  <input {...upsert_pedido.fields.cliente.as('text')} />
</form>
```

**3. Datos traídos desde el componente**

```svelte
<!-- MAL -->
<script>
  let datos = $state([])
  onMount(async () => { datos = await (await fetch('/api/pedidos')).json() })
</script>
```

Reemplazo: el mismo del patrón 1. Un `+server.ts` queda solo para webhooks, OAuth, binarios y healthcheck.

**4. Escritura que no refresca en el servidor**

```ts
// MAL: el componente hace `await delete_pedido(id); await get_pedidos(filtro).refresh()` (dos viajes)
// BIEN: el cliente pide y el servidor responde en la misma respuesta
delete_pedido(id).updates(get_pedidos)                 // componente
await requested(get_pedidos, 5).refreshAll()           // dentro del command o form
```

Una query sin argumentos se refresca con `void get_resumen().refresh()` dentro del handler. Si el cliente pide `.updates(q)` y el servidor no la atiende, esa query queda en error.

## Componentes

**5. Svelte 4** — `on:click` → `onclick`; `export let x` → `let { x } = $props()`; `$: y = x * 2` → `const y = $derived(x * 2)`; `<slot />` → `{@render children()}`; `createEventDispatcher` → prop función; `<svelte:component this={C} />` → `<C />`; `$page` de `$app/stores` → `page` de `$app/state`.

**6. Sintaxis reemplazada** — `{@const x = …}` → `{const x = $derived(…)}`; `use:accion` → `{@attach accion}`; `class:activo={ok}` → `class={['base', ok && 'activo']}`; `{#await promesa}` para datos remotos → `await` dentro de la región; `pushState(url, state)` → `goto(url, { shallow: true, state })`; `invalidateAll()` → `refreshAll()`.

**7. `await` de datos fuera de una región**

```svelte
<!-- MAL: un error de la consulta reemplaza la pantalla completa -->
<script lang="ts">
  const pedidos = $derived(await get_pedidos({ estado }))
</script>

<!-- BIEN: el error queda dentro de la región, con identificador y reintento -->
<Region nombre="pedidos">
  {const pedidos = $derived(await get_pedidos({ estado }))}
  …
</Region>
```

**8. Envío o comando sin captura** — `form.submit()` dentro de `try/catch`; `comando(args).catch(avisar)`. Un boundary no captura errores de event handlers.

**9. Formularios** — editar es `upsert_x.for(registro.id)` con valores en `.as(tipo, valor)`, no `fields.set(registro)` (un `reset` no lo limpia); el `name` lo genera `.as(...)`; el botón se deshabilita solo con `pending`.

**10. `$effect` que calcula o copia**

```ts
// MAL
let total = $state(0)
$effect(() => { total = items.reduce((s, i) => s + i.monto, 0) })
// BIEN (y mejor aún: el total viene de la consulta)
const total = $derived(items.reduce((s, i) => s + i.monto, 0))
```

El `$state` se muta directo (`lista.push(x)`, `obj.campo = 1`); sin spread.

**11. Navegación** — `<Button href={resolve('/pedidos/nuevo')}>` en vez de `onclick={() => goto(...)}`. Filtro, pestaña y página son `$state` de la página y argumentos de la query; no se sincronizan con la URL (`page.url.searchParams`, `goto('?estado=…')`).

**12. shadcn y Lucide** — `import * as Card from '#lib/components/ui/card/index.ts'` y `<Card.Root>`; `Select.Value` no existe (el texto va en `Select.Trigger`); `import Plus from '@lucide/svelte/icons/plus'`.

**13. UI nativa** — `AlertDialog` en vez de `confirm()`; la región con `Skeleton` en vez de un spinner; tokens (`text-destructive`, `text-muted-foreground`, `bg-muted`) en vez de colores crudos.

## Remote functions y TypeScript

**14. Ubicación y nombre** — todo `*.remote.ts` vive en la carpeta de ruta de su feature. El nombre es el identificador del span en la telemetría: `get_pedidos_por_estado`, no `get_data`.

**15. Módulos** — `#lib/server/db/index.ts` (alias de `package.json#imports`, con extensión) en vez de `$lib/server/db`; `$app/env/private` en vez de `$env/static/private`; `dev` desde `$app/env`; `Response.json(x)` en vez de `json(x)`.

**16. Errores**

```ts
// MAL
try { error(404, { message: 'No encontrado', code: 'NOT_FOUND' }) } catch (e) { return { ok: false } }
// BIEN: lanza, con mensaje para el usuario y código estable
error(404, 'Pedido no encontrado', { code: 'NOT_FOUND' })
```

**17. Filas procesadas en JavaScript** — `where`, `order by`, `limit`, `count(*) filter (where …)`, `group by` y ventanas en la consulta. Guía: `../../b2-build-feature/references/sql-first.md`. Excepción: la tabla de `bt1-data-table`, que explora en el navegador un conjunto con tope.
