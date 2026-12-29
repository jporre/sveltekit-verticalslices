# Anti-patrones SvelteKit (errores clásicos de devs React)

Ejemplos de código de cada anti-patrón. La lista canónica y su numeración viven inline en SKILL.md (Área 4); este archivo usa la misma numeración.

## 1. Navegación con JS en vez de HTML

**Anti-patrón**: Usar `goto()` o callbacks para navegación simple.

```svelte
<!-- MAL -->
<Button onclick={() => goto('/ruta')}>Ir</Button>

<!-- BIEN -->
<Button href="/ruta">Ir</Button>
<a href="/ruta">Ir</a>
```

`goto()` solo se justifica después de una acción programática (submit, delete, etc).

## 2. Fetch manual (o load con datos) en vez de remote functions

**Anti-patrón**: Crear endpoints API y luego fetchear desde el componente con useEffect/onMount — o devolver datos de negocio desde `load()` (los datos viven en remote functions; el guard de página vive en `hooks.server.ts`, ver slice-spec §Reglas de datos).

```svelte
<!-- MAL: fetch manual estilo React -->
<script>
import { onMount } from 'svelte'
let data = $state(null)
onMount(async () => {
  const res = await fetch('/api/items')
  data = await res.json()
})
</script>

<!-- BIEN: remote function -->
<script>
import { get_items } from './data.remote'
const items = $derived(await get_items())
</script>
```

## 3. $effect para computar valores (en vez de $derived)

**Anti-patrón**: Usar `$effect` para sincronizar estado derivado.

```svelte
<!-- MAL -->
<script>
let selectedIds = $state([])
let selectedCount = $state(0)
$effect(() => {
  selectedCount = selectedIds.length
})
</script>

<!-- BIEN -->
<script>
let selectedIds = $state([])
let selectedCount = $derived(selectedIds.length)
</script>
```

`$derived` es reactivo y sin side-effects. `$effect` solo para efectos reales (DOM, timers, logs).

## 4. Immutabilidad innecesaria (spreads para actualizar estado)

**Anti-patrón**: Copiar objetos/arrays con spread para "disparar" reactividad.

```svelte
<!-- MAL: patrón React de inmutabilidad -->
<script>
let user = $state({ name: '', email: '' })
function update() {
  user = { ...user, name: 'Alice' }  // innecesario
}
</script>

<!-- BIEN: mutación directa (Svelte 5 lo trackea) -->
<script>
let user = $state({ name: '', email: '' })
function update() {
  user.name = 'Alice'
}
</script>
```

## 5. Slot syntax (Svelte 4) en vez de snippets (Svelte 5)

**Anti-patrón**: Usar `<slot />` que es sintaxis de Svelte 4.

```svelte
<!-- BIEN: Svelte 5 -->
<script>
let {children, header} = $props()
</script>

<!-- MAL: Svelte 4 -->
<slot />
<slot name="header" />
{@render children()}
{@render header?.()}
```

## 6. Eventos con on: (Svelte 4) en vez de on\* (Svelte 5)

```svelte
<!-- MAL: Svelte 4 -->
<button on:click={handler}>Click</button>

<!-- BIEN: Svelte 5 -->
<button onclick={handler}>Click</button>
```

## 7. Named imports de shadcn-svelte (en vez de namespace)

**Anti-patrón**: Importar componentes shadcn individualmente.

```svelte
<!-- MAL -->
<script>
import { Card, CardHeader, CardTitle } from '$lib/components/ui/card'
</script>

<!-- BIEN -->
<script>
import * as Card from '$lib/components/ui/card'
</script>
<Card.Root><Card.Header><Card.Title>...</Card.Title></Card.Header></Card.Root>
```

## 8. Select.Value (no existe)

**Anti-patrón**: Usar `<Select.Value>` que no existe en shadcn-svelte.

```svelte
<!-- MAL -->
<Select.Trigger><Select.Value>Elegir...</Select.Value></Select.Trigger>

<!-- BIEN -->
<Select.Trigger placeholder="Elegir..." />
```

## 9. Lucide icons con import destructurado

```svelte
<!-- MAL -->
<script>
import { Plus } from 'lucide-svelte'
import { Plus } from '@lucide/svelte'
</script>

<!-- BIEN -->
<script>
import Plus from '@lucide/svelte/icons/plus'
</script>
```

## 10. Remote function mal ubicada (prohibido)

Ningún archivo `.remote.ts` vive bajo `src/lib/`. Las remote functions van dentro de la carpeta del feature, con el layout que declara el CLAUDE.md del repo: plano (`src/routes/<feature>/data.remote.ts`) o con `server/` (`src/routes/<feature>/server/*.remote.ts`).

## 11. Mutación que no refresca sus queries en el servidor

Un `command` no refresca nada por sí solo. El refresco va dentro del `command` o `form`, después de la escritura, con los mismos argumentos que la pantalla usa: viaja en la misma respuesta, sin segundo viaje.

```typescript
// MAL: la lista queda con datos viejos, o el componente hace otro viaje con pendientesQ.refresh()
export const mark_done = command(schema, async ({ id }) => {
  requireUser()
  await db.update(tareas).set({ hecha: true }).where(eq(tareas.id, id))
})

// BIEN: el servidor refresca en la misma respuesta
export const mark_done = command(schema, async ({ id }) => {
  requireUser()
  await db.update(tareas).set({ hecha: true }).where(eq(tareas.id, id))
  get_pendientes().refresh()
})
```

Si la query tiene filtros que el servidor no conoce, el cliente pide `.updates(get_x)` y el servidor responde con `requested(get_x, N).refreshAll()`; `.withOverride(...)` se agrega para una actualización optimista.

## 12. try/catch envolviendo error() o redirect()

**Anti-patrón**: Capturar las excepciones de control de flujo de SvelteKit.

```typescript
// MAL — SvelteKit no puede manejar el error/redirect
try {
  if (!user) error(401, {message: '...', code: 'AUTH_REQUIRED'})
} catch (e) {
  console.error(e) // silencia el error de SvelteKit
}

// BIEN — dejar que SvelteKit lo maneje
if (!user) error(401, {message: '...', code: 'AUTH_REQUIRED'})
```

Si necesitas try/catch por otra razón, usa `isHttpError()` o `isRedirect()` para re-lanzar los de SvelteKit.

## 13. Errores sin estructura (message + code)

```typescript
// MAL
error(400, 'Algo salio mal')
error(400, {message: 'Error'}) // falta code

// BIEN
error(400, {message: 'Titulo muy corto', code: 'INVALID_TITLE_LENGTH'})
```

## 14. Filas procesadas en JavaScript en vez de en la consulta

PostgreSQL filtra, ordena, pagina y calcula. Los filtros son `$state` y viajan como argumentos de la query. Guía completa: `../../b2-build-feature/references/sql-first.md`.

```svelte
<!-- MAL: trae todas las filas y las procesa en el navegador -->
<script>
const todas = $derived(await get_solicitudes())
let estado = $state('abierta')
let filtradas = $derived(todas.filter(s => s.estado === estado))
let total_horas = $derived(filtradas.reduce((a, s) => a + s.horas, 0))
</script>

<!-- BIEN: la consulta entrega filas y total; la página solo guarda el filtro -->
<script>
let estado = $state('abierta')
const resultado = $derived(await get_solicitudes({ estado }))
</script>
```

Lo mismo dentro de `data.remote.ts`: un `.filter`, `.reduce` o `.sort` sobre el resultado de una consulta va en el `where`, en un agregado o en el `order by`.

Excepción: la tabla de `bt1-data-table`, que explora en el navegador un conjunto con tope.

## 9b. UI nativa en vez de shadcn-svelte (tokens y componentes del tema)

**Anti-patrón**: `confirm()`/`alert()` nativos, spinner/texto de carga donde va `Skeleton`, o colores crudos (`text-red-500`, hex) donde hay token semántico.

```svelte
<!-- MAL -->
async function handleDelete(id: string) {
  if (!confirm('Delete?')) return
  ...
}
<p class="text-gray-400">Sin datos</p>

<!-- BIEN — AlertDialog + tokens (referencia completa: b2-build-feature/references/shadcn-ui.md) -->
<AlertDialog.Root bind:open={!!deleteId}>
  <AlertDialog.Action onclick={() => handleDelete(deleteId)}>Eliminar</AlertDialog.Action>
</AlertDialog.Root>
<p class="text-muted-foreground">Sin datos</p>
```

Nota: el estado global mutable en servidor (variables a nivel de módulo en `.server.ts`) se cubre en el Área 3 (seguridad) y en `security-checklist.md`, sección 6.

## SK3 (solo si el context snapshot dice `SK_MAJOR=3`)

Marcar como hallazgo; detalle en `../../b2-build-feature/references/sveltekit-3.md`:

- `$app/stores` → `$app/state`
- imports `$env/...` o `$app/environment` → `$app/env/private`, `$app/env/public`, `$app/env`
- `invalidateAll` → `refreshAll`
- `pushState`/`replaceState` → `goto(url, { shallow: true, state })`
- `json()`/`text()` de `@sveltejs/kit` → `Response.json` / `new Response`
- `base`/`assets`/`resolveRoute` de `$app/paths` → `resolve`/`asset`
- `svelte.config.js` con opciones, o `$lib` en vez de `#lib` con extensión
- `error(status, { message, code })` → `error(status, 'msg', { code })`
- `redirect` a URL externa sin `{ external: true }`
- `<input name="...">` escrito a mano dentro de un `form` remoto (usar `fields.campo.as(...)`), o `use:enhance` de `$app/forms` mezclado con `.enhance(...)` remoto
- `event.url`/`event.params`/`event.route` dentro de `query` (lanza), o usados para decidir permisos en `form`/`command`
- `redirect` dentro de un `command` o de un guard compartido con `command` (usar `error(401, ...)`)

Prácticas completas (caché, refresh, forms, SSR, producción): `../../b2-build-feature/references/sveltekit-3-remote-functions.md`.
