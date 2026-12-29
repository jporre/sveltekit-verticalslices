# Sintaxis vigente: lo que tu entrenamiento trae viejo

Objetivo: Svelte 5.63+ y SvelteKit 3.7+. Los modelos escriben por reflejo Svelte 4, SvelteKit 2 y React. Cada fila de la izquierda es un error en un PR de este pipeline: `check-slice.sh` marca las mecánicas y b6 las demás.

Ante una duda de API, la documentación vigente se pide en un comando, no de memoria:

```bash
npx -y @sveltejs/mcp list-sections
npx -y @sveltejs/mcp get-documentation 'kit/remote-functions,svelte/declaration-tags'
```

## Datos y formularios (SvelteKit)

| Vas a escribir | Escribe |
| --- | --- |
| `export const load` en `+page.server.ts` / `+page.ts` | `query` en `data.remote.ts`; la página hace `await get_x(args)` |
| `export const actions`, `<form method="POST" action="?/crear">` | `form` remoto: `<form {...crear_x.enhance(...)}>` |
| `use:enhance` de `$app/forms` | `.enhance(async form => { ... await form.submit() ... })` de la instancia remota |
| `<input name="titulo" bind:value>` dentro de un form remoto | `<input {...f.fields.titulo.as('text')} />` |
| `fetch('/api/x')` desde un componente, `+server.ts` interno | remote function |
| `onMount(async () => { datos = await ... })` | `{const datos = $derived(await get_x())}` dentro de `<Region>` |
| `$effect(() => { get_x(id).then(...) })` | `$derived(await get_x(id))`: se repite sola cuando cambia `id` |
| `{#await promesa}…{:then}…{/await}` para datos remotos | `await` directo en el markup; el estado de espera es de `<Region>` |
| `invalidate('x')`, `invalidateAll()` | el `command` o `form` refresca en el servidor; para todo: `refreshAll()` |
| `q.refresh()` en el componente después de un `command` | `requested(get_x, N).refreshAll()` en el servidor y `.updates(get_x)` en el cliente |
| `import { page } from '$app/stores'`, `$page.url` | `import { page } from '$app/state'`, `page.url` |
| `pushState(url, state)`, `replaceState(url, state)` | `goto(url, { shallow: true, state })`, y `replace: true` para reemplazar |
| `goto(url, { keepFocus: true, noScroll: true, replaceState: true })` | `goto(url, { reset: false, replace: true })` |
| `data-sveltekit-keepfocus`, `data-sveltekit-noscroll`, `data-sveltekit-…="off"` | `data-sveltekit-reset="false"`; el valor `"off"` ahora es `"false"` |
| filtro, pestaña o página en la URL (`page.url.searchParams`, `goto('?estado=…')`, `$effect` que copia a la dirección) | `let estado = $state('todos')`; la query lo recibe como argumento y se repite sola |
| `$lib/server/db` | `#lib/server/db/index.ts`: alias de `package.json#imports`, con extensión |
| `$env/static/private`, `$env/dynamic/public`, `$app/environment` | `$app/env/private`, `$app/env/public`, `$app/env`; variables declaradas en `src/env.ts` |
| `error(404, { message, code })` | `error(404, 'mensaje', { code })` |
| `json(x)`, `text(s)` de `@sveltejs/kit` | `Response.json(x)`, `new Response(s)` |
| `base`, `assets`, `resolveRoute` de `$app/paths` | `resolve('/ruta/[id]', { id })`, `asset('/logo.svg')` |
| `redirect(307, 'https://otro.sitio')` | `redirect(307, url, { external: true })` |
| `svelte.config.js` | opciones dentro de `sveltekit({...})` en `vite.config.ts` |
| `handleValidationError` | `handleError` con `kind: 'validation'` |
| tipos de hooks desde `@sveltejs/kit` | `@sveltejs/kit/hooks`; tipos remotos desde `$app/server` |
| `try { error(401) } catch {}`, `return { status: 401 }` | `error(401, 'Sesión requerida', { code })`: lanza, no se atrapa ni se retorna |

## Componentes (Svelte)

| Vas a escribir | Escribe |
| --- | --- |
| `export let titulo` | `let { titulo } = $props()` |
| `$: total = a + b` | `const total = $derived(a + b)` |
| `let x = 0` reactivo implícito | `let x = $state(0)`; solo lo que debe ser reactivo |
| `$effect(() => { total = a + b })` | `$derived(a + b)`. Un derivado se puede reasignar: vuelve a su expresión cuando esta cambia |
| `on:click={f}`, `on:submit\|preventDefault` | `onclick={f}`; `event.preventDefault()` dentro del handler |
| `createEventDispatcher()` | una prop función: `let { onguardar } = $props()` |
| `<slot />`, `<slot name="pie">`, `$$slots` | `{@render children()}`, `{@render pie?.()}` y `{#snippet pie()}…{/snippet}` |
| `{@const total = a * b}` | `{const total = $derived(a * b)}` (declaration tag; también `{let x = $state(0)}`) |
| `use:accion` | `{@attach accion}` |
| `class:activo={ok}` | `class={['base', ok && 'activo']}` |
| `<svelte:component this={C} />` | `<C />` |
| `<svelte:self />` | `import Self from './Este.svelte'` y `<Self />` |
| `writable()`, `readable()`, `$store` | `$state` en un archivo `.svelte.ts` o una clase con campos `$state` |
| `setContext('k', v)` / `getContext('k')` | `export const [getX, setX] = createContext<T>()` |
| `onMount(() => window.addEventListener(...))` | `<svelte:window onkeydown={...} />`, `<svelte:document ... />` |
| `$state([...filas grandes])` que solo se reemplaza | `$state.raw([...])` |
| `{#each filas as f, i (i)}` | `{#each filas as f (f.id)}`: clave de entidad, nunca el índice |
| `{#key id}` para reiniciar un hijo | `$derived` en el hijo; `{#key}` destruye y recrea su contenido |
| `if (browser) { ... }` dentro de `$effect` | nada: un efecto no corre en el servidor |

## Reflejos de React

| Vas a escribir | Escribe |
| --- | --- |
| `const [v, setV] = useState(0)` | `let v = $state(0)`; se muta directo (`v++`, `obj.campo = 1`) |
| `useMemo(() => x * 2, [x])` | `$derived(x * 2)`; sin lista de dependencias |
| `useEffect(() => { fetch(...) }, [])` | `$derived(await get_x())` |
| `setLista([...lista, nuevo])` | `lista.push(nuevo)` |
| `onClick`, `onChange`, `className` | `onclick`, `oninput` o `bind:value`, `class` |
| `onSubmit={e => { e.preventDefault(); fetch(...) }}` | `form` remoto |
| `<Button onClick={() => navigate('/x')}>` | `<Button href={resolve('/x')}>`; `goto` solo después de una acción |
| `{children}`, render props | `{@render children()}`, snippets con parámetros |
| estado de carga y de error a mano (`loading`, `error`) | `<Region>` con sus snippets `pending` y `failed` |

## Configuración que el repo debe tener

`vite.config.ts`:

```ts
sveltekit({
  compilerOptions: { runes: true, experimental: { async: true } },
  experimental: { remoteFunctions: true },
  tracing: { server: true },
})
```

`package.json`: `"imports": { "#lib": "./src/lib/index.js", "#lib/*": "./src/lib/*" }`. Mínimos de SvelteKit 3: Node 22.17, TypeScript 6, Vite 8, `@sveltejs/vite-plugin-svelte` 7.

Las remote functions y `await` en componentes siguen marcadas como experimentales: una versión menor puede cambiar la API. Conserva el lockfile y comprueba en la documentación vigente antes de actualizar.

## shadcn-svelte y Lucide

- Componentes con partes: `import * as Card from '#lib/components/ui/card/index.ts'` y `<Card.Root>`. Sin partes: `import { Button } from '#lib/components/ui/button/index.ts'`.
- `Select.Value` no existe: el texto va en `Select.Trigger`.
- Iconos: `import Plus from '@lucide/svelte/icons/plus'`, nunca el import con llaves desde la raíz.
