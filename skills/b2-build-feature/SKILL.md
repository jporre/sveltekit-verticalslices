---
name: b2-build-feature
# model/allowed-tools omitidos a propósito: hereda los de la sesión
description: 'Construye una pantalla SvelteKit (CRUD, form, dashboard, página de datos) desde una descripción directa ("crear pantalla"), una tarea de Plan (KEY-N) o un issue #N. PR y merge son de b7/b10.'
---

# Build Feature

Un feature son DOS archivos: `+page.svelte` y `data.remote.ts`. Un tercero necesita una razón de la tabla de `references/slice-spec.md`.
El camino más corto: **PostgreSQL arma el resultado -> una remote function lo entrega -> la página lo lee con `$derived(await ...)`**.

**Build lazy: stop at the first rung that holds.** Need it at all? (YAGNI, skip and say so) → stdlib/SvelteKit does it? → native platform feature (`<input type="date">`, CSS, DB constraint)? → already-installed dep? → one line? → only then the minimum code. No abstraction nobody asked for, no service layer for CRUD, no `query → fn → drizzle-wrapper → fn → query` indirection — the remote function queries Drizzle directly. Fewest files, shortest working diff. A deliberate shortcut is written in the feature's docs, not in a code comment. Full discipline: `references/simplicity-ladder.md`.

## Contrato de remote functions

1. Las remote functions son la única vía de datos del feature. Sin `load()`, sin `+page.server.ts` y sin `+server.ts` para consumo interno.
2. La primera línea de cada función es el guard: `requireUser()` o `requirePermission('verbo:sustantivo')`. La seguridad vive dentro de la función, no en el layout.
3. Toda entrada se valida con zod. No confíes en un id que llega del cliente: compruébalo contra el usuario.
4. SQL-first: PostgreSQL filtra, ordena, pagina, agrupa y calcula, y entrega la forma que la pantalla pinta, en el menor número de viajes. JavaScript no agrega ni vuelve a filtrar filas. Sin consultas dentro de un ciclo. Guía completa: `references/sql-first.md`.
5. La página lee con `$derived(await get_x({ ...filtros }))`. Los filtros son `$state` (o la URL) y viajan como argumentos validados; al cambiar uno, la lectura se repite sola. El tipo de la pantalla es el retorno de la query. Excepción: una pantalla de `bt1-data-table` lee `.current`, porque usa `.withOverride` y muestra el estado de carga.
6. Después de un command o form, el refresco viaja en la misma respuesta. Si el servidor conoce los argumentos: `get_x(args).refresh()` después de la escritura. Si la query depende de filtros que solo conoce la página: el cliente pide `.updates(get_x)` (con `.withOverride(...)` si es optimista) y el servidor responde `await requested(get_x, 10).refreshAll()`.
7. Un command que cambia permisos vacía las cachés de permisos y de sesión.
8. Los formularios usan el form remoto con `field.as(...)`, y `.for(id)` cuando hay uno por registro. Sin la abstracción Form de shadcn-svelte.
9. Estas reglas se comprueban con un test de estructura del repo, no con revisión manual.

## Colocation

**The route folder IS the feature folder.** Todo el código de la pantalla vive en `src/routes/<feature>/`: página, remote functions y componentes. `src/lib/` queda mínimo: solo lo compartido de verdad (shadcn `$lib/components/ui`, `$lib/server/db`, auth, helpers que usan 3 features o más). Ningún `*.remote.ts` bajo `src/lib/`. Sin `src/lib/features/`, sin wrappers delgados.

Layout interno: plano por defecto (`data.remote.ts` junto a `+page.svelte`). Si el `CLAUDE.md` del repo define otro layout dentro de la carpeta (`server/`, `ui/`, `tests/`, `docs/`), sigue ese.

**Sin comentarios en `src/`.** El porqué va en la documentación del feature (`README.md` o `docs/`, según el repo).

**Canonical spec: `references/slice-spec.md`** — la regla de `$lib`, la tolerancia legacy (editar un feature existente sigue SU patrón) y cuándo un feature tiene documentación. Ante la duda sobre dónde va un archivo, gana ese spec.

**SvelteKit 3**: si el context snapshot dice `SK_MAJOR=3`, aplica `references/sveltekit-3.md` (`#lib` con extensión, `$app/env`, `error(status, msg, { code })`, etc.). Los ejemplos de este skill usan la sintaxis SK2. Antes de escribir remote functions en SK3, lee también `references/sveltekit-3-remote-functions.md`: sus reglas de autenticación y autorización son obligatorias, y sus "Criterios de revisión" se suman a la Fase 3.

## Entry Points

1. **Descripción directa** — el usuario describe el feature en la terminal. Sigue a Phase 0.
2. **Tarea** — una tarea de Plan (`KEY-N`, MCP `plan`: `get_issue_by_number`) o un issue de GitHub (`#N`: `gh issue view <N> --json number,title,body,comments`). Lee el cuerpo y TODOS los comentarios al inicio de Phase 1: las decisiones viven en los comentarios.
3. **Carril de b7/b10** — el worktree y la rama ya existen: salta Phase 0. La verificación, el commit y el reporte siguen `../b7-issue-to-pr/references/carril.md`; este skill aporta el cómo construir.

## STOP: You Are Not Writing React

These mistakes happen every single time. Read this table before writing ANY code:

| About to write (WRONG)                            | Write this instead (CORRECT)                                                      |
| ------------------------------------------------- | --------------------------------------------------------------------------------- |
| `const [val, setVal] = useState()`                | `let val = $state(initial)`                                                       |
| `onChange={(e) => setVal(e.target.value)}`        | `{...form.fields.name.as('text')}` in forms; `bind:value` only for non-form state |
| `onSubmit={e => { e.preventDefault(); fetch() }}` | `form.enhance()` — see Form Trap below                                            |
| `useEffect(() => { fetch('/api/') }, [])`         | `$derived(await get_items())`                                                     |
| `<button onClick={handler}>`                      | `<button onclick={handler}>`                                                      |
| `on:click={handler}` (Svelte 4)                   | `onclick={handler}`                                                               |
| `export let data` (Svelte 4)                      | `let { data } = $props()`                                                         |
| `$: computed = x * 2` (Svelte 4)                  | `let computed = $derived(x * 2)`                                                  |
| `<slot />`                                        | `{@render children()}`                                                            |
| `try { error(401) } catch {}`                     | Just `error(401, {...})` — it throws by design                                    |
| `return { status: 401 }`                          | `error(401, { message: '...', code: '...' })`                                     |
| `import { Card } from 'ui/card'`                  | `import * as Card from '$lib/components/ui/card'`                                 |
| `<Select.Value>text</Select.Value>`               | `<Select.Trigger placeholder="text" />` (Value missing)                           |
| `<Button onClick={() => goto('/x')}>`             | `<Button href="/x">`                                                              |
| `const doubled = useMemo(() => x*2, [x])`         | `let doubled = $derived(x * 2)`                                                   |
| Separate create + edit forms                      | ONE upsert form with optional `id`                                                |

For the comprehensive React-to-Svelte guide, read `references/svelte5-not-react.md`.

### The Form Trap (Your #1 Error Source)

React trains you to handle forms with onSubmit + preventDefault + state + fetch. **SvelteKit remote functions handle all of that for you:**
el `<form>` se conecta con spread `{...upsert_x.enhance(...)}`, cada input con `{...upsert_x.fields.name.as('text')}`, y el modo edit se pre-popula con `upsert_x.fields.set({...})`. Nada de onsubmit + fetch manual. Patrón completo con código: `references/forms-recipe.md`.
- Decisión de diseño UI (qué componente shadcn para qué patrón, tokens semánticos, dark mode, confirmación destructiva): `references/shadcn-ui.md`.

## Workflow: 4 Phases

### Phase 0: Branch

**ALWAYS create a branch before writing any code.** Nunca trabajar sobre la rama default.

```bash
git checkout -b feat/<KEY-N|issue>-<feature-name>    # e.g., feat/CUST-42-product-crud
git checkout -b fix/<KEY-N|issue>-<description>      # e.g., fix/87-login-redirect
git checkout -b feat/<feature-name>                  # sin tarea
```

Patrón de nombre configurable vía `git config b-pipeline.branchPattern` (o env
`B_PIPELINE_BRANCH_PATTERN`), placeholders `{type}` `{issue}` `{slug}`; default
`{type}/{issue}-{slug}`. Con lib.sh sourceado (`. "$PLUGIN_ROOT/scripts/lib.sh"`):
`git checkout -b "$(bp_branch_name feat <issue> <slug>)"`.

**No worktrees para features simples** — una rama normal basta.
Si hace falta aislamiento, crea el worktree con `b1-add-worktree`: un `git worktree add`
directo lo BLOQUEA el hook PreToolUse del plugin (se salta los symlinks de env y el puerto
que provisiona `setup-worktree.sh`):

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root" 2>/dev/null || ls -d "$HOME"/.claude/plugins/marketplaces/b-pipeline* 2>/dev/null | head -1)"
. "$PLUGIN_ROOT/scripts/lib.sh"
bash "$PLUGIN_ROOT/skills/b1-add-worktree/scripts/setup-worktree.sh" "feat/<feature-name>" "$(bp_default_branch)" --headless
```

### Phase 1: Clarify

**Si viene de una tarea**, lee el cuerpo y todos los comentarios (ver Entry Points). Las aclaraciones y los cambios de alcance suelen estar en los comentarios.

**Explorar barato, antes de leer.** Con `.codegraph/` en el repo, primero `codegraph_explore` (MCP) o `codegraph explore "<símbolos>"` (shell): devuelve el source de los símbolos y quién los llama en una sola llamada. Sin codegraph: `rg -l` para ubicar y `Read` con `offset/limit`. Nunca volcar un archivo de más de 200 líneas al contexto (ni `cat` ni `Read` entero); `node_modules/` solo a través de un `Agent(Explore)` que devuelva un resumen. El contexto debe quedar bajo ~100k tokens: sobre eso el harness compacta y se pierde el plan.

**If the user described the feature directly**, and the request is already clear (entity, operations, screens), skip to Phase 2.

Otherwise, confirm in 1-2 questions:

1. **What entity?** Fields, types, relationships
2. **What operations?** List + Create/Edit + Delete? Filters? Pagination?

Then propose the file structure — everything colocated in the route folder:

```
src/routes/<feature>/
  +page.svelte               # The page itself (UI here; imports ./data.remote)
  data.remote.ts             # query + form + command — all data ops (SQL-first)
```

Esos dos archivos son el feature. Los types salen del retorno de cada query; si un componente necesita nombrar uno, `export type` desde `data.remote.ts`. Only add more files — all colocated in the same folder — when justified:

- `<Feature>Form.svelte`, `<Feature>Table.svelte` — componentes del feature, PascalCase: cuando un bloque se repite o `+page.svelte` ya no se lee de una pasada
- `schemas.ts` — only if the client needs the zod schema (form `preflight` validation)
- `<nombre>.server.ts` — lógica de servidor que no cabe con claridad en `data.remote.ts`, NOT for simple CRUD
- `*.spec.ts`, `*.svelte.spec.ts`, `*.e2e.ts` — tests, junto al archivo que prueban
- `README.md` — solo si hay una decisión o un porqué que el código no explica
- sub-routes (`new/`, `[id]/`) get their own colocated `+page.svelte`; their data also comes from `../data.remote.ts`

### Phase 1.5: Análisis de impacto (condicional)

**Trigger:** el plan modifica símbolos EXISTENTES — un helper compartido de `$lib`, un `*.remote.ts` que ya tiene consumidores, o `schema.ts`. **Skip greenfield:** si el plan solo crea archivos nuevos en `src/routes/<feature>/`, salta esta fase.

Antes de escribir código, arma la lista de archivos afectados por cada símbolo a modificar:

- Con `.codegraph/` en el repo: tool `codegraph_impact` sobre el símbolo.
- Sin codegraph: `rg -l '<simbolo>' src`

**Crecimiento de alcance:** si la lista trae archivos fuera del feature que NO están en el plan, resuélvelo ANTES de codear: se agregan al plan de forma explícita, o se dice en el reporte que la tarea es más grande de lo previsto. Nunca tocar archivos no planificados en silencio.

### Phase 2: Build

Write files in this exact order. Use absolute paths, avoid cd. **Batch file writes** — escribe
todos los archivos y verifica una sola vez. El código copy-paste completo de cada step vive en
`references/feature-templates.md` (Template 1); acá solo el orden, nombres y gotchas. Para editar
un feature legacy existente, sigue su patrón interno.

**Step 1: La forma de los datos** — anota qué muestra la pantalla y con qué estructura (columnas
del listado, indicadores, series, detalle). Esa forma es el retorno de la query y el tipo de la
pantalla: sin archivo de types. Si la tabla no existe, crea el schema Drizzle primero, con sus
constraints e índices (skill `postgresql-table-design` si está disponible).

**Step 2: Remote functions** (`data.remote.ts`) — el archivo CORE, SQL-first: una consulta arma la
forma del Step 1 (`references/sql-first.md`: qué herramienta de PostgreSQL para qué necesidad,
cómo escribirla con Drizzle y cuándo medir con `EXPLAIN (ANALYZE, BUFFERS)`).
**Antes de crear cualquier remote function, buscar una igual o parecida y extenderla** — una función sirve a todas las pantallas que la necesiten, se crea UNA vez:

```bash
rg -n 'export const (get|list|upsert|create|update|delete)_?<entidad>' src/routes --glob '*.remote.ts'
rg -n '<tabla-drizzle>' src/routes --glob '*.remote.ts'
```

Si existe: importarla desde su carpeta (`import { get_x } from '../<pantalla>/data.remote'`) o extenderla (parámetro opcional, campo extra) y dejarla en la lista de Phase 1.5. Crear otra solo si el contrato es genuinamente distinto, y decirlo en el resumen.

`query` (list) + `form` (UN upsert con `id` opcional) + `command` (delete). El archivo remote vive
en la carpeta del feature, nunca bajo `src/lib/` (el cliente lo importa). Cumple el contrato de
arriba: guard en la primera línea (`requireUser()` de `$lib/server`, ver `references/slice-spec.md`;
b6 marca BLOCKER si falta), autorización de cada recurso contra la sesión y validación zod —
detalle en `references/sveltekit-3-remote-functions.md`.

**Step 3: Page** (`+page.svelte`) — la UI va directo en `+page.svelte`: importa `./data.remote`
y componentes de `./`; sin wrapper `<Feature>Page.svelte`. Filtros en `$state` y query con `$derived(await get_x({ ...filtros }))`,
form con `{...upsert_x.enhance(...)}` + `fields.as(...)`. El refresco sigue la regla 6 del contrato (`references/sveltekit-3-remote-functions.md`, sección «Caché, concurrencia y actualizaciones»).
Una pantalla que lista, filtra o exporta registros usa el skill `bt1-data-table`: no armes la tabla a mano.

**Step 4: Protección de página** — no crear `+page.server.ts`, `+layout.server.ts` ni `+page.ts`.
Los datos los protege el guard de cada remote function; la página la protege `hooks.server.ts`
(por `event.route.id`). Si la ruta nueva no queda cubierta por el hook, agregarla ahí.

When a feature needs more screens, split into components and sub-route folders
(`new/+page.svelte`, `[id]/+page.svelte`) — the route folder IS the feature folder (ver Colocation).

### Phase 3: Verificar

1. Mientras editas, corre los tests de los archivos tocados.
2. Conformidad del slice: `bash "$PLUGIN_ROOT/skills/b2-build-feature/scripts/check-slice.sh"` debe
   terminar en `SLICE_CHECK ok`. Cada `VIOLATION` se corrige antes de seguir. b6 corre el mismo check.
3. Con todo en commit, `bash "$PLUGIN_ROOT/scripts/local-ci.sh" . cambio`, una vez. Su última línea
   (`LOCAL_CI=...`) va en el cuerpo del PR.
4. La prueba en navegador se hace cuando el cambio es de interfaz y la sesión tiene servidor de
   desarrollo; un subagente de un lote no la hace. Cómo: `references/verification-checklist.md`.

El reporte dice qué se probó y qué no.

**Demo con video.** Se graba solo a pedido, nunca en cada PR. Es una prueba funcional de Playwright
con `video: 'on'` que queda en el repo, junto al feature. Si el repo ya tiene guiones de demo, se
corren con su reinicio de base. Una demo que el cambio toca se corre antes del reporte.

### Phase 4: Finalize

1. **Documentación del feature, solo si hay un porqué** — una decisión, regla de negocio no obvia,
   atajo deliberado o problema conocido que el código no explica. Va en la documentación del feature
   (`README.md` o `docs/`, según el repo). Si el feature ya la tiene y el cambio la invalida,
   actualízala en el mismo cambio. Sin porqué, no se crea (ver `references/slice-spec.md`).
2. **Commit on the branch** — invoke `Skill b-pipeline:b3-git-commit` (in pi: load
   `skills/b3-git-commit/SKILL.md` with `read` and follow it). Pásale la tarea: con `KEY-N` cada
   mensaje empieza con `KEY-N `; con `#N` agrega `Refs #N`. Do NOT hand-write `git add` +
   `git commit`. Después del commit, corre el paso 3 de la Fase 3.
3. **Report to user** — qué se construyó, qué se probó, qué queda listo para merge. El PR lo abre
   `b4-pull-request` con `--plan=KEY-N` o `--issue=N`.

## Golden Rules
1. **Auth in remote functions** — `requireUser()` importado de `$lib/server`, never in services
2. **Colocate in the route folder** — the route folder IS the feature folder (ver Colocation y `references/slice-spec.md`)
3. **SQL-first.** PostgreSQL filtra, ordena, pagina y calcula; la página lee con `$derived(await ...)`. `$derived` sobre filas ya traídas es solo para presentación (see `references/sql-first.md`)
4. **snake_case functions** — `get_items`, `upsert_item`, `delete_item`
5. **Lazy ladder** — stop at the first rung that holds; no unrequested abstraction; sin comentarios en `src/`; el porqué va en la documentación del feature (see `references/simplicity-ladder.md`)
6. **Explore cheap** — codegraph (or `rg -l`) before reading; never dump a file over 200 lines or anything from `node_modules/` into the context; keep the context under ~100k tokens (compaction at ~164k loses the plan)

Todo lo demás (upsert único, `$derived` para queries, `fields.as`, namespace imports, `error()` throws, `href`) ya vive en la tabla STOP de arriba.

## When to Read References

| Situation                                     | Read                                   |
| --------------------------------------------- | -------------------------------------- |
| Where does this file go? / layout doubts      | `references/slice-spec.md`             |
| React->Svelte doubts                          | `references/svelte5-not-react.md`      |
| Tempted to add a layer/abstraction/dependency | `references/simplicity-ladder.md`      |
| Need copy-paste templates                     | `references/feature-templates.md`      |
| Agregados, indicadores, ranking, búsqueda, JSONB, índices, `EXPLAIN` | `references/sql-first.md` (+ skill `postgresql-optimization`) |
| Prueba en navegador                           | `references/verification-checklist.md` |
| Feature has 4+ screens                        | `references/complex-features.md`       |
| URL-synced page state (filter/tab/month)      | `references/url-synced-state.md`       |
| Screen has a create/edit form (`form()` + shadcn) | `references/forms-recipe.md`        |
| Screen lists/filters/exports DB records       | `bt1-data-table` skill (`../bt1-data-table/SKILL.md`) — invoke it, do NOT hand-roll the table |
| SK3: auth, caché/refresh, forms, SSR, producción con remote functions | `references/sveltekit-3-remote-functions.md` |
| Remote function details / forms               | `using-remote-functions` skill         |
| Drizzle / Postgres table patterns             | `postgresql-table-design` skill        |
| Svelte 5 runes                                | `svelte-runes` skill                   |
| Auth & permissions                            | `../b6-pr-review/references/security-checklist.md` |

> Los skills externos (`using-remote-functions`, `postgresql-table-design`, `postgresql-optimization`, `svelte-runes`)
> son del entorno del usuario: si no aparecen en la lista de skills disponibles, seguir con las references del plugin y decirlo en el reporte. Si un skill externo contradice el contrato de arriba, gana el contrato.

## Complexity Guide

| Size                               | Files | Approach                                                           |
| ---------------------------------- | ----- | ------------------------------------------------------------------ |
| Simple (1 entity, 1 screen)        | 2     | Implement directly                                                 |
| Medium (2-3 entities, 2-3 screens) | 3-6   | Brief plan, implement screen by screen with verification           |
| Complex (3+ entities, 4+ screens)  | 6-12  | Read `references/complex-features.md` FIRST, then screen by screen |

**Critical for medium/complex:** build by SCREEN not by LAYER. Each screen must pass its tests
and work before starting the next. This prevents the "50 tasks complete, feature broken"
failure mode. Read the complex features reference for the full strategy.
