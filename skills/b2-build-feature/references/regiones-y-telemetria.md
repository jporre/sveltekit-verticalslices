# Regiones aisladas y telemetría

Dos objetivos. Un error en un bloque de datos no bota la pantalla. Y todo error y toda llamada al servidor se puede ubicar en la telemetría por un nombre: la región, la remote function y un identificador de error.

Comprobado en un navegador con SvelteKit 3.7.0 y Svelte 5.63.0.

## Los tres nombres

| Nombre | Dónde se define | Dónde aparece |
| --- | --- | --- |
| Remote function (`get_pedidos`) | `export const` en `data.remote.ts` | span `sveltekit.remote.call`, atributos `sveltekit.remote.call.name`, `.type` y `.file`; ruta `/_app/remote/<hash>/get_pedidos` en logs y en la pestaña de red |
| Región (`pedidos`) | `<Region nombre="pedidos">` | `data-region`, `data-region-pending`, `data-region-error` en el DOM; la prueba de navegador los lee |
| Error (`errorId`) | `handleError` de `hooks.server.ts` y `hooks.client.ts` | log del servidor, atributo `error.id` del span raíz, y en pantalla dentro de la región que falló |

Por eso el nombre de una remote function es `verbo_sustantivo`, único y descriptivo. `get_data` o `load_all` no dicen nada en una traza.

## `Region`: un bloque de datos, un boundary

`src/lib/components/Region.svelte` (lo copia `browser-check.sh . --crear`; plantilla en `templates/Region.svelte`):

```svelte
<script lang="ts">
  import type { Snippet } from 'svelte'
  import { refreshAll } from '$app/navigation'

  let { nombre, children }: { nombre: string; children: Snippet } = $props()
</script>

<svelte:boundary>
  <div data-region={nombre}>{@render children()}</div>

  {#snippet pending()}
    <div data-region-pending={nombre} aria-busy="true" class="bg-muted h-10 animate-pulse rounded-md"></div>
  {/snippet}

  {#snippet failed(error, reset)}
    {const e = $derived(error as App.Error & { errorId?: string })}
    <p data-region-error={nombre} data-error-id={e.errorId} role="alert" class="text-destructive text-sm">
      {e.message}
      {#if e.errorId}<small>({e.errorId})</small>{/if}
      <button type="button" class="underline" onclick={() => refreshAll().finally(reset)}>Reintentar</button>
    </p>
  {/snippet}
</svelte:boundary>
```

Uso en una página:

```svelte
<Region nombre="resumen">
  {const resumen = $derived(await get_resumen())}
  <p>{resumen.abiertos} abiertos</p>
</Region>

<Region nombre="pedidos">
  {const pedidos = $derived(await get_pedidos({ estado }))}
  …
</Region>
```

Reglas:

- **Un `await` de datos vive dentro de una región.** Un `await` en el `<script>` de la página suspende el componente completo: su error sube al boundary del layout o a `+error.svelte` y la pantalla entera desaparece.
- **Una región por bloque que puede fallar por separado.** Dos consultas que la pantalla necesita juntas van en la misma región; el resumen y la lista van en regiones distintas.
- **`nombre` es estable y único en la pantalla.** Es lo que busca la prueba de navegador y lo que cita un reporte de error.
- **Reintentar es `refreshAll().finally(reset)`.** `reset` solo vuelve a pintar el contenido y la query conserva su error; `refreshAll()` la pide de nuevo. Nunca `location.reload()`.
- **El mensaje que se muestra ya es seguro.** El error pasó por `handleError`: llega como `App.Error`, sin stack ni texto interno.
- **El esqueleto se ajusta a la forma del contenido** con `class` del componente del repo (`Skeleton`). No se agrega un spinner aparte.
- **Durante SSR una región muestra su `pending`** y el contenido llega por una llamada remota desde el navegador. Esa llamada es el span que se ve en la telemetría. Una página pública que necesita el contenido en el HTML inicial usa `<svelte:boundary>` solo con `failed`.
- **Un boundary no captura errores de event handlers.** Un `command` o un envío de formulario llevan su `try/catch` o `.catch(...)` y avisan con `toast.error`. Un `form` sin `try/catch` reemplaza la pantalla por `+error.svelte` cuando el handler lanza.

## `handleError`: un identificador por error, en servidor y en navegador

SvelteKit pasa por `handleError` todo error, incluidos los que captura un boundary. Con este hook, las regiones muestran un mensaje seguro y un identificador que existe también en el log.

`src/app.d.ts`:

```ts
declare global {
  namespace App {
    interface Error {
      code?: string
      errorId?: string
    }
  }
}
export {}
```

`src/hooks.server.ts`:

```ts
import type { HandleServerError } from '@sveltejs/kit/hooks'

export const handleError: HandleServerError = ({ kind, error, event }) => {
  if (kind === 'app' || kind === 'framework') return error
  const errorId = crypto.randomUUID()
  event.tracing.root.setAttribute('error.id', errorId)
  console.error(JSON.stringify({ errorId, kind, ruta: event.route.id ?? event.url.pathname, error: String(error) }))
  return { message: 'No fue posible completar la operación', errorId }
}
```

`src/hooks.client.ts`: el mismo cuerpo con el tipo `HandleClientError` y sin la línea de `event.tracing`. Si el repo tiene un colector de errores de navegador, se llama ahí.

- `kind === 'app'` es un `error(...)` del propio código y `kind === 'framework'` es un 404 o similar: son seguros y pasan sin cambio.
- `kind === 'validation'` (un argumento que no pasó el schema) y `kind === 'unknown'` reciben identificador. Se registran solo metadatos: nunca el cuerpo de la petición ni datos del usuario.
- En una llamada remota `event.route.id` es `null` y `event.url.pathname` trae el nombre de la función.
- `handleError` nunca lanza.
- Un error ya transformado en el servidor no pasa de nuevo por el hook del navegador.

## Trazas

`vite.config.ts` lleva `tracing: { server: true }` dentro de `sveltekit({...})`. El colector se configura en `src/instrumentation.server.ts`, que SvelteKit carga antes que la aplicación. Sin colector configurado los spans no se exportan.

SvelteKit emite un span por `handle`, por cada remote function llamada desde el navegador y por cada `+server.ts`. Para sumar contexto, el guard compartido anota el span raíz:

```ts
export function requireUser() {
  const { locals, tracing } = getRequestEvent()
  if (!locals.user) error(401, 'Sesión requerida', { code: 'AUTH_REQUIRED' })
  tracing.root.setAttribute('user.id', locals.user.id)
  return locals.user
}
```

- `getRequestEvent()` se llama antes del primer `await`.
- Atributos de negocio (`pedido.id`, `tenant.id`) se anotan con `tracing.current.setAttribute(...)` dentro de la remote function, solo cuando ayudan a encontrar un caso. Nunca datos personales ni secretos.
- Una librería que no aparece instrumentada se deja fuera del bundle del servidor con `ssr.external` en `vite.config.ts`.

## Una vez por repo

Estas piezas son transversales y se crean una sola vez, no por pantalla: `Region.svelte`, `handleError` en los dos hooks, `App.Error`, `tracing` en `vite.config.ts` e `instrumentation.server.ts`. Si falta alguna cuando construyes una pantalla, agrégala en el mismo PR y dilo en el reporte.
