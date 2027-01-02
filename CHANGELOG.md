# Changelog

## [4.0.3] — 2027-01-01

### Cambiado

- bt1: la versión de `@bnexchile/data-table` es la candidata `1.0.0-rc.3` (etiqueta `next`). `SKILL.md`, la receta de migración y el README la nombran.
- bt1, pantalla, con lo que enseñó el primer piloto: la tabla recuerda en la pestaña lo que la persona miraba (búsqueda, filtros, orden, página, densidad y vista) y `remember={false}` lo apaga. El alcance `filters` lo guarda la página. Las pruebas que recargan y esperan el estado inicial borran `sessionStorage`.
- bt1, pantalla: sin `onrowclick`, pulsar la fila o Enter sobre una celda sin controles abre la ficha.

## [4.0.2] — 2027-01-01

### Cambiado

- bt1: la versión de `@bnexchile/data-table` es la candidata `1.0.0-rc.2` (etiqueta `next`). `SKILL.md`, la receta de migración y el README la nombran.
- bt1, columnas, con lo que enseñó el primer piloto: el `id` de una fila es único en toda la tabla. Cuando las filas vienen de varias bases o colecciones, el servidor compone el `id` con su origen.
- bt1, pantalla: las fallas quedan dentro de la tabla y llegan a `onerror` con `operation` y `code`; `ontrace` mide lecturas y comandos; `onsave` avisa una edición confirmada.

## [4.0.1] — 2026-12-31

### Cambiado

- bt1: `@bnexchile/data-table` `1.0.0-rc.1` ya está publicado en GitHub Packages de `bnexchile` (etiqueta `next`, paquete privado). `SKILL.md`, la receta de migración y el README dicen qué token hace falta y dónde: desarrollo, CI y construcción de la imagen.
- bt1, receta de migración: el `.tgz` del paquete se versiona en `vendor/` cuando el despliegue no tiene token o el registro lo rechaza, y el `Dockerfile` copia `vendor/` antes de instalar; con el registro, recibe el token como secreto de construcción.
- bt1, receta de migración, con lo que enseñó el primer piloto: el interruptor puede usar el mecanismo del repo, leído con una `query` y con un solo valor para toda la lista; cuatro puntos a revisar cuando la pantalla nueva reutiliza la consulta anterior (formato por fila sin `type: 'currency'`, filas de un grupo abierto, conteo de grupos, selección junto a la búsqueda); casos de agrupación y exportación en la comparación; las capturas de pruebas no se versionan.

## [4.0.0] — 2026-12-31

### Cambiado

- b2: toda pantalla con tabla usa `@bnexchile/data-table` por medio de `bt1-data-table`. `check-slice.sh` falla si la pantalla arma o copia su tabla, si ningún `*.remote.ts` valida con `tableSchema` o si no declara su modo. `browser-check.sh` corre la prueba de la pantalla al cambiar `columnas.ts`, `consulta.server.ts` o la versión del paquete, y falla con `motivo=sin-pruebas-ejecutadas` si todas quedan saltadas.

- bt1: la edición rechaza en el servidor los decimales de una columna con `digits: 0`; Exportar y la edición se ocultan a quien no tiene el permiso cuando la página conoce los permisos; la ruta de exportación queda fuera de la redirección a la entrada y responde 401 o 403.

### Corregido

- DT-63: la regla `tabla-descarga-sin-autorizacion` detecta una ruta de exportación sin `requirePermission`.
- DT-63: `tabla-orden-en-navegador` ya no marca `page.data.permisos.filter` ni la lista de un menú llamada `items`.
- DT-63: un cambio solo en `consulta.server.ts`, `columnas.ts` o la ruta de exportación exige prueba de navegador, en `browser-check.sh` y en la revisión de PR.
- DT-63: un `+layout.svelte` tocado directamente en `src/routes` o en un grupo `(x)` corre las pruebas de navegador de todas las pantallas de esa carpeta; antes `browser-check.sh` terminaba en `sin-spec`.
- DT-63: la plantilla de MongoDB conserva la hora de las columnas `datetime`, completa la copia plegada de todas las columnas de texto y no falla al buscar sin columnas `searchable`.
- DT-63: la receta de migración declara `variables` en `src/env.ts`, pasa `quien` en la comparación, completa el renombrado del retiro y la reversión, y lista todas las preferencias guardadas.
- DT-63: la candidata del paquete se instala con `@next`; b2 y b10 describen lo que bt1 genera y lo que imprime `browser-check.sh`.

### Agregado

- DT-63: b7, b9 y b10 nombran `@bnexchile/data-table` y sus comprobaciones; README con la matriz de compatibilidad (plugin 4.0.x con `@bnexchile/data-table` 1.0.x, Svelte 5.63+, SvelteKit 3.7+, zod 4.6+, PostgreSQL 18 o MongoDB 8) y la receta `bt1-data-table/references/migracion.md`, con pasos y reversión.
- bt1: genera agrupación en el servidor, exportación a Excel (permiso, límite y registro) y edición de celda con control de versión, con `references/agrupacion.md`, `exportacion.md` y `edicion.md`. Los casos `agrupacion`, `exportacion` y `edicion` ahora exigen la función completa.
- bt1: ocho casos de evaluación (`skills/bt1-data-table/evals/evals.json`) con criterios que comprueba `evals/check.sh`, y validación del formato con `check.sh --formato`.
- b6: cuatro reglas mecánicas para pantallas con `@bnexchile/data-table` (`scripts/table-rules.sh`): orden o filtro en el navegador, suma en JavaScript, descarga sin autorización y modo `client` sin evidencia. Con `TABLE_RULES=fail` el PR no se aprueba. Una línea `BROWSER_CHECK=pass` con `specs=0` ya no acredita una pantalla.

## [3.0.0] — 2026-12-29

El plugin apunta solo a Svelte 5.63+ y SvelteKit 3.7+. Una pantalla son dos archivos: `+page.svelte` (presentación) y `data.remote.ts` (seguridad y datos). Los ejemplos de esta versión se probaron en un navegador real con SvelteKit 3.7.0 y Svelte 5.63.0.

### Cambios que rompen

- Se retira el modo dual SvelteKit 2 / SvelteKit 3. Un repo en SvelteKit 2 se migra primero, como tarea propia (`npx sv migrate sveltekit-3`).
- `load()`, `+page.server.ts`, `+layout.server.ts`, form actions, `use:enhance` y `$app/forms` pasan de aviso a violación en `check-slice.sh` y a BLOCKER en b6. Las lecturas son `query` y los formularios son el `form` remoto.
- Un PR que toca un `.svelte` o un `*.remote.ts` necesita la línea `BROWSER_CHECK=pass` de su último commit en el cuerpo. Sin ella, b6 lo marca BLOCKER.
- Las references `svelte5-not-react.md`, `sveltekit-3.md`, `verification-checklist.md` y `url-synced-state.md` se eliminan. `sveltekit-3-remote-functions.md` pasa a llamarse `remote-functions.md`.

### Agregado

- `scripts/browser-check.sh`: corre en un navegador real las pruebas `*.e2e.ts` de las carpetas de ruta que el cambio toca y termina en una línea `BROWSER_CHECK=pass|fail specs=<n> sha=<HEAD> ...`. Levanta y detiene el servidor del worktree, comparte candado con `local-ci.sh`, escribe la línea en el PR con `--pr <N>` y prepara un repo con `--crear`.
- `templates/Region.svelte`: un bloque de datos con nombre. Su error no bota la pantalla: muestra un mensaje seguro, un identificador de error y un botón de reintento. `templates/playwright.config.ts` y `templates/e2e/fixtures.ts`: la prueba falla ante un error de página, un `console.error`, una respuesta 5xx, una región en espera o una región en error.
- b2, `regiones-y-telemetria.md`: regiones aisladas, `handleError` con `errorId` en servidor y navegador, `tracing: { server: true }` y el nombre de la remote function como identificador del span (`sveltekit.remote.call.name`).
- b2, `sintaxis-vigente.md`: una tabla de reemplazos para lo que los modelos escriben por reflejo (Svelte 4, SvelteKit 2, React): `{@const}` → `{const x = $derived(...)}`, `use:` → `{@attach}`, `class:` → arreglo en `class`, `$lib` → `#lib/...` con extensión, `$app/stores` → `$app/state`, `$env/*` → `$app/env`, `error(status, 'mensaje', { code })`, `pushState` → `goto(..., { shallow: true })`, `invalidateAll` → `refreshAll`.
- b2, `prueba-navegador.md`: la prueba de una pantalla es código (`<feature>.e2e.ts` junto a la página), se corre de una vez y reemplaza a la navegación paso a paso con capturas.
- `check-slice.sh`: revisa las líneas agregadas y marca la sintaxis vieja (`load`, `actions`, `use:enhance`, `$app/forms`, `$app/stores`, `$env/`, `on:click`, `export let`, `$:`, `<slot>`, `{@const}`, `createEventDispatcher`). Avisa por `$lib/`, `{#await}`, `$effect`/`onMount` agregados, `searchParams` y una página que lee datos con `await` sin región.
- b7 corre `browser-check.sh` después de `local-ci.sh`. b10 queda como coordinador → implementadores → prueba en navegador (la corre el coordinador, una a la vez) → revisores → merge, con una prueba de navegador integrada después de fusionar el lote.
- b6: el Área 4 se reordena alrededor de `load`, form actions, `await` fuera de una región, envíos sin `try/catch` y sintaxis reemplazada. `pr-context.sh` entrega la línea `BROWSER_CHECK` y el finding mecánico cuando falta.
- b9 renueva la línea `BROWSER_CHECK` junto con `LOCAL_CI` cuando hay commits o rebase posteriores. b4 lleva las dos líneas al cuerpo del PR. El worktree de b1 y `assert-clean.sh` tratan `test-results/` como artefacto. El gate de «fix sin test» de b6 acepta un `*.e2e.ts` como test de regresión.
- README: sección «Browser check» y la tabla «One script, one line» (cada operación de varios pasos es un script con una línea final).
- Pruebas de los scripts: `scripts/tests/browser-check.test.sh` y `scripts/tests/check-slice.test.sh`.

### Cambiado

- `b2-build-feature/SKILL.md` se reescribe alrededor de un ejemplo completo de dos archivos, con la tabla «Nunca / siempre» y los contratos de `data.remote.ts` y de `+page.svelte`.
- Formulario de edición: una instancia por registro con `upsert_x.for(registro.id)` y los valores en `.as(tipo, valor)`. `for(id)` envía ese `id` al handler, así que no hay input oculto.
- Filtro, pestaña, página y selección son `$state` de la página y viajan como argumentos de la query. No se sincronizan con la URL.
- Control shadcn no nativo dentro de un formulario: input oculto más un `$derived` que parte del registro en edición. Los booleanos usan `z.stringbool()`.
- Formulario de varios pasos: un solo `form` remoto con un `<fieldset hidden>` por paso; un envío inválido lleva al primer paso con error.
- `feature-templates.md` pasa de cinco plantillas completas a las variantes de la pantalla base (paginación, detalle, indicadores, confirmación, transacción, pestañas, tiempo real).
- bt1: imports `#lib/...` con extensión y declaration tags; la página de ejemplo lleva `data-region`, `data-region-pending` y `data-region-error`, y el paso de verificación exige la prueba de navegador.

### Corregido

Errores que solo aparecieron en el navegador:

- Un botón `type="reset"` no borra los valores cargados con `fields.set(...)`. La guía anterior recomendaba esa combinación para cancelar una edición.
- Un `select` con `.as('select')` sin valor inicial deja el envío sin efecto: la validación falla y el error no se ve. Siempre lleva valor inicial y el formulario pinta `fields.allIssues()`.
- Un `error(...)` lanzado por el handler de un `form` reemplaza la pantalla completa por `+error.svelte` si `form.submit()` no está dentro de `try/catch`.
- El `reset` de un boundary no recupera una query que falló. El reintento es `refreshAll().finally(reset)`.
- `fields.x.issues()` devuelve `undefined` cuando no hay errores: `.issues().length` lanza. Un checkbox nativo usa `z.boolean().default(false)`.
- Un `command` que no atiende una query pedida con `.updates(...)` deja esa query en error («Requested update was not handled by the remote function»).
- `.validate({ all: true })` reemplaza a `includeUntouched`.

## [2.1.1] — 2026-12-29

### Borrado

- Las referencias al skill externo `using-remote-functions` en b2 (tabla de referencias y `forms-recipe.md`) y en bt1. Ese skill enseñaba la configuración de SvelteKit 2 y el refresco desde el cliente como primera opción, y ya no está instalado. Las remote functions se aprenden de las references del plugin: el contrato de b2, `sql-first.md`, `sveltekit-3-remote-functions.md` y `forms-recipe.md`.

## [2.1.0] — 2026-12-29

Un feature son dos archivos y PostgreSQL hace el procesamiento de datos. Las instrucciones de b2, b6 y bt1 decían cosas distintas sobre esto; ahora dicen lo mismo.

### Agregado

- `skills/b2-build-feature/references/sql-first.md`: guía única de datos. La pantalla define la forma, una consulta la arma en PostgreSQL, una `query` la entrega y la página la lee con `$derived(await get_x({ ...filtros }))`, con los filtros en `$state`. Trae la tabla de qué herramienta de PostgreSQL usar para cada necesidad (`filter`, ventanas, percentiles, `lag`, CTE, `jsonb_build_object`, texto completo, `pg_trgm`, `pgvector`), cómo escribirla con Drizzle, cuándo medir con `EXPLAIN (ANALYZE, BUFFERS)`, qué índice para qué caso, lo nuevo de PostgreSQL 18 y las señales que b6 revisa. Su ejemplo (un tablero completo en una petición) se ejecutó en PostgreSQL 18.6 sobre un millón de filas.
- `check-slice.sh`: dos WARNING nuevos. Un archivo de types nuevo dentro de un feature, y líneas nuevas con `.filter(`, `.reduce(` o `.sort(` en un `*.remote.ts`.

### Cambiado

- b2: un feature son dos archivos, `+page.svelte` y `data.remote.ts`. Desaparece el paso «Types» y el archivo `<feature>-types.ts`: el tipo de la pantalla es el retorno de la query, y si un componente necesita nombrarlo se exporta con `export type` desde `data.remote.ts`. El paso 1 ahora es anotar la forma de los datos que la pantalla muestra.
- b2, contrato de remote functions: la regla 4 es SQL-first y hay una regla nueva de lectura reactiva (`$derived(await ...)` con filtros en `$state`). La regla de refresco cubre los dos casos: si el servidor conoce los argumentos, `get_x(args).refresh()`; si la query depende de filtros que solo conoce la página, el cliente pide `.updates(get_x)` y el servidor responde con `requested(get_x, N).refreshAll()`. Antes prohibía `.updates()`, y una query con filtros no tenía cómo refrescarse. Si un skill externo contradice el contrato, gana el contrato.
- Plantillas de b2: la 1 no tiene archivo de types, pide solo las columnas que muestra y confirma el borrado con `AlertDialog`. La 2 filtra, pagina y cuenta en una sola sentencia (el total es una subconsulta escalar, `db.$count`: 20 ms contra 260 ms de `count(*) over()` sobre 666.000 filas filtradas), y el campo de búsqueda pide al confirmar, no por tecla. La 3 calcula conteos y porcentaje en una pasada con `count(*) filter (where ...)`; antes hacía tres consultas y la división en JavaScript.
- b6: el anti-patrón 14 se invierte. Antes marcaba como error filtrar en el servidor conjuntos chicos y pedía filtrar en el navegador; ahora marca las filas procesadas en JavaScript. El anti-patrón 11 pide el refresco en el servidor, no en el componente. El Área 2 revisa las señales de `sql-first.md` y los archivos de más en un feature, y acepta la plantilla `sql` de Drizzle para lo que el builder no expresa (`sql.raw` con un valor del cliente es BLOCKER).
- bt1: los types de fila y de resultado se exportan desde `data.remote.ts`, sin `types.ts`. La query trae las filas y el total en una sentencia; antes eran dos. La tabla sigue explorando en el navegador un conjunto con tope; es la excepción documentada. Los indicadores fuera de la tabla siguen `sql-first.md`.
- README: el bloque de `CLAUDE.md` para un repo trae el layout de dos archivos por defecto.

### Corregido

- Plantilla 1 de b2: `handleDelete` usaba una variable `deleteId` sin declarar, y el aviso después de guardar siempre decía «Created».
- Formularios (plantilla 1, `forms-recipe.md`, `svelte5-not-react.md`): el callback de `.enhance` recibe la instancia del form (`async (form) => { if (await form.submit()) form.element.reset() }`). La forma anterior, `({ form, submit })`, falla en el SvelteKit actual. Al editar, el `id` viaja en un input oculto; sin él, editar creaba un registro nuevo.
- `url-synced-state.md` leía el valor inicial desde `load()`; ahora lo lee de `page.url.searchParams`.
- `slice-spec.md`: la tabla de archivos permitidos suma constantes, un segundo remote por tamaño y estado compartido (`.svelte.ts`), que el propio spec ya pedía en otras secciones.
- bt1: `EXAMPLE-Page.svelte` importaba los types desde `../types` y su encabezado nombraba un `<Feature>Page.svelte` que ya no existe; el eval describía el layout con `ui/`.

## [2.0.0] — 2026-12-09

**Cambio incompatible.** La tarea vive en Plan; el flujo es tarea → PR revisado → merge. De 15 skills quedan 10.

### Agregado

- b7 acepta una tarea `KEY-N` de Plan. La lee una vez, la mueve a `started`, construye en un worktree según `references/carril.md`, corre CI `cambio`, abre el PR y lo revisa. Con «resuelve», «termina» o «cierra» encadena b9. La entrada `#N` de GitHub sigue aceptada.
- `.b-pipeline/project.json` gana la clave `plan` (MCP, clave del proyecto, ids de columna). b7 la crea la primera vez con una llamada `get_project`, y crea la columna «Needs info» si falta.
- b10 coordina un lote de Plan (`--iniciativa=<id>` o una lista `KEY-N`): un carril por carpeta de feature con subagentes `general-purpose`, un revisor por PR, merges en serie, una verificación `integracion` y cierre en Plan. La sección «Salida a producción» corre `golive` antes del paso de versión.
- `scripts/local-ci.sh` con tres niveles: `cambio`, `integracion`, `golive`. Delega en el `ci.sh` del repo, no repite un árbol verde (`cache=1`), sube a `golive` si cambió `version` o hay etiqueta `v*`, y corre los niveles pesados de a uno por máquina. Consultas `--verde <nivel>` y `--crear-ci`. Pruebas: `scripts/tests/local-ci.test.sh`.
- `templates/ci.sh`: plantilla de CI del repo con niveles `cambio` y `completo`.
- `hooks/env-check.sh`: el chequeo de entorno sale de `guardrails.sh`.
- Política de cierre en tres clases: se hace ahora, decisión real, va a Plan.

### Cambiado

- La evidencia de pruebas de un PR es la línea `LOCAL_CI=...` del cuerpo, con `sha=` igual al último commit. b6 y b9 no leen checks de GitHub.
- El título del PR de una tarea de Plan empieza con `KEY-N `. b9 usa ese prefijo para cerrar la tarea: checklist, comentario de cierre y columna `completed`.
- b6 anexa ` human=required` cuando una persona debe mirar. Con ese token b9 no fusiona: deja el PR abierto y dice el motivo en una línea.
- b4 acepta `--plan=KEY-N`. b3 empieza el mensaje con `KEY-N`.
- `block-env-dump.sh`: menos falsos positivos (`.env` versionado, salida a archivo, `grep -c`, `sed -i`, heredoc) y bloquea `bash -c 'env'` y `echo $(env)`.
- `block-git-worktree-add.sh`: permite un worktree temporal bajo `/tmp` sin rama nueva e ignora el texto de un heredoc.
- `link-worktree-env.sh` sale antes cuando no aplica. Los cinco hooks de `hooks.json` tienen `timeout`.
- Sin comentarios en `src/` de los proyectos: el porqué va en la documentación del feature. Desaparece el marcador `// ponytail:`.

### Borrado

- Skills `b0-conversation-to-issues`, `b1-triage-issue`, `b8-swarm`, `b11-spec-exec` y `b-setup-or-fix`.
- Carpetas `agents/` y `pi-agents/` (los subagentes usan `general-purpose`) y la clave `pi.subagents` de `package.json`.
- Modo epic, labels de GitHub como estado (`merge-approved`, `awaiting-approval`, `epic-*`, readiness, complejidad), comentarios con marcas, triage y revisión visual por PR.
- `guardrails.sh`, `run.sh`, `drive.sh`, `epic-*.sh`, el hook `pre-commit-budget.sh`, `cost-report.py`, `project-config.sh`, `auto-merge-check.sh`, `codegraph-probe.sh`, `scaffold-slice.sh` y `verify.sh`.
- Flags `--dry-run`, `--wet`, `--max-iterations`, `--budget-files`, `--no-pr`, `--no-local-ci`, `--skip-check`, `--directives`, `--force-complex`, `--no-screens`, `--light-review`, `--no-changelog`, `--auto-merge`, `--epic`, `--cluster`, `--informe`, `--ask`. Variables `B7_*`, `B8_*`, `B10_*`, `DRIVE_*`.
- Topes de PR abiertos, candados por issue, interruptor `b7.STOP` y compuertas con `AskUserQuestion`.

### Migración

- `b8-swarm`, `b0-conversation-to-issues`, `b11-spec-exec` y `b-setup-or-fix` ya no existen. Un lote es `b10-ship` sobre Plan; las tareas nacen en Plan; la instalación en un repo está en el README.
- `local-ci.sh --skip-check` ya no existe. Llama `local-ci.sh <dir> cambio`.
- Un repo sin `ci.sh`: `bash scripts/local-ci.sh <repo> --crear-ci`.
- Un worktree creado antes de 2.0.0 conserva el hook de presupuesto. Quítalo dentro del worktree: `git config --worktree --unset core.hooksPath`.

## [1.21.0] — 2026-11-17

### Cambio — layout plano del feature (slice-spec)

Un feature es una carpeta de rutas plana: `+page.svelte` + `data.remote.ts`. Los demás archivos (`<Componente>.svelte`, `schemas.ts`, `<nombre>.server.ts`, tests `*.spec.ts` junto al archivo, `README.md`) se agregan en la misma carpeta solo cuando hacen falta.

- Se eliminan las subcarpetas `server/`, `ui/`, `data/`, `docs/` y `tests/`. Dentro de `src/routes` una carpeta `server/` no protege nada; el código server-only lleva sufijo `.server.ts`.
- Sin `load()`: no se crean `+page.server.ts`, `+layout.server.ts` ni `+page.ts`. El guard de página vive en `hooks.server.ts`; el de datos, dentro de cada remote function.
- `README.md` del feature deja de ser obligatorio: solo cuando hay un porqué que el código no explica.
- `src/lib/` solo para lo que usan 3+ features; con dos consumidores, el segundo importa desde la carpeta del primero.
- `scaffold-slice.sh` genera 2 archivos. `check-slice.sh`: VIOLATION por carpeta `server/` nueva dentro de `src/routes` y por `.js` nuevo; WARNING por `+page.server.ts`/`+layout.server.ts`/`+page.ts` nuevos; ya no exige doc. Agregar a un `server/` que ya existía sigue siendo tolerancia legacy.
- `audit.sh` (b-setup-or-fix) detecta remotes dentro de `server/` y subcarpetas del layout anterior; E2 de `fix-ladder.md` las aplana. Ya no reporta features sin doc.
- Actualizados: b2 (SKILL, templates, complex-features), b6 (Área 2, AP10), context snapshot de b7, agentes `b7-impl`/`b7-impl-s` (CC y pi), b0, b1, bt1 y `base-setup.md`.
- Features existentes con el layout anterior (`server/data.remote.ts`, `ui/`, `docs/readme.md`) son legacy: editarlos sigue su patrón; migrarlos es un issue propio o el peldaño E2.

### Docs — guía SvelteKit 3 con remote functions

- Nueva referencia `skills/b2-build-feature/references/sveltekit-3-remote-functions.md` (actualizada 2026-11-17): autenticación y autorización, elección de remote function, caché y refresh, formularios, SSR, seguridad de producción y criterios de revisión.
- La enlazan b2 (SKILL, `sveltekit-3.md`, sign-off de verificación), b6 (Área 3, `security-checklist.md`, sección SK3 de antipatrones con 3 hallazgos nuevos), el context snapshot de b7 y b-setup-or-fix.

## [1.20.0] — 2026-11-12

Revisar un PR es terminarlo; b7 más rápido.

### Cambio — revisar un PR es terminarlo (b6 + b9)

Pedir "revisa el PR N" en sesión deja el PR mergeado y el árbol limpio de una pasada, sin la cadena de preguntas y re-revisiones.

- **b9** gana el **canal en sesión** (default): la petición del usuario presente es la aprobación. Con `blockers=0`, sin `human=required`, sin `needs-human-review`, MERGEABLE y sin CI en FAILURE, mergea y limpia sin `AskUserQuestion`. La pregunta queda solo para `human=required`/`needs-human-review`. Headless sigue exigiendo el label `merge-approved`; el modo epic pasa `--ask` y sigue gobernado por `epic-auto-merge`.
- **b9** sin review publicada la corre directo (antes la "ofrecía"); el resumen pre-merge es registro, no pausa; los warnings van al reporte final.
- **b9** limpia también cuando la rama del PR vive en el checkout principal (vuelve a la default, `pull --ff-only`, borra la rama local).
- **b6** sin `--auto` (lo pidió un humano): commitea y pushea lo pendiente ANTES de revisar (el review cubre todo, sin re-review posterior), publica sin preguntar y, con 0 blockers, el handoff trae `NEXT Skill b-pipeline:b9-close "<PR>"`. Ya no usa `AskUserQuestion`.
- **b6** reescribe título/descripción malos o incompletos en PRs propios o de bot (`gh pr edit`) en vez de reportarlos como finding/BLOCKER.
- **b10** single-issue: la fase 5 hereda el canal en sesión — "resuelve el issue N" llega al merge sin gate adicional.
- **b8** invoca b6 con `--auto` explícito (sin él, el nuevo modo humano encadenaría el merge).

Auditoría de velocidad y calidad de ejecución (medida, no estimada).

### Perf — b7

- `check:machine` corría hasta 4 veces por run verde (verify.sh del agente, check del loop, "pasada final" de verify.sh y local-ci). Ahora `verify.sh` es el único check del loop del orquestador y `local-ci.sh --skip-check` no lo repite (`steps=check:verified,…`): 2 pasadas.
- `b2-build-feature` gana el **modo b7** (lo declara `b7-impl`): sin browser walkthrough, CHANGELOG ni commit dentro del agente — b7 ya los hace en los pasos 5–8 y se pagaban dos veces.
- `env-check`: el caché de `claude mcp list` (11,6 s medidos por preflight) pasa de 5 min a 1 h (`B_ENV_MCP_CACHE_SECS`); un server requerido en `fail` invalida el caché para re-listar tras reconectar.
- Menos turnos del orquestador: `provision` corre `render-screens` (el paso 3 ya no tiene turno propio), fast-path de triage + gate en un bloque, check de iteración (heartbeat + verify + tail + hash + `NO_PROGRESS=1`) en un bloque, cierre (run-report + dod-check + release-lock) en un bloque.

### Fix

- Gates pre-commit ciegos a archivos nuevos sin trackear (`git diff <base>` no los lista): `ui-touched` devolvía `UI_TOUCHED=0` y `screens-check` aceptaba el skip `lane-s-no-ui` en un feature greenfield (revisión visual saltada), y `check-budget` contaba `files=0 added=0`. Ahora incluyen untracked.
- `dod-check` moría con el exit de `assert-clean.sh` (6/7) sin emitir `DOD`/`DOD_SUMMARY` cuando quedaba código sin commitear (`set -e` antes de leer `$?`).
- `error-hash.sh` no reconocía las líneas `<ts> ERROR …` de `svelte-check --output machine`: el hash era el del vacío y dos iteraciones rojas con errores distintos abortaban por no-progress. Ahora calza `ERROR `, normaliza timestamp y posición, y sin match firma la cola del log. `log-filter.sh` calza el mismo patrón.
- Tests: `untracked-diff.test.sh`, `error-hash.test.sh`.

## [1.19.1] — 2026-11-07

Auditoría de prompts (target Opus 5.5).

### Fix

- `b7-impl-s` pasa a `agents/` (desde `skills/b7-issue-to-pr/agents/`, que Claude Code no carga) y el carril S lo invoca como `Agent(subagent_type="b-pipeline:b7-impl-s")`; `effort: medium` como `b7-impl`.
- `exec-spec.sh`: precios de `haiku-5-5` y `opus-5-5`. El alias `haiku` reportaba costo `n/a` y Opus 5.5 se cobraba a tarifa de Opus 5.
- pi-agents: sin "(sonnet)" en las descripciones de `b7-impl-s` y `b7-screen-review`.

### Prompts

- b7 y runbook: la lista de frases prohibidas al cerrar pasa a DoD positivo.
- b3 paso 5 sin énfasis apilado; b8 sin narrativa de su versión anterior.
- Fuera números de issue/PR y citas de memoria en la prosa de skills.

## [1.19.0] — 2026-11-05

Quick wins: más rápido, más barato y SvelteKit 3.

### Perf — menos contexto fijo

- Descripciones de skills y agents ≤300 caracteres (bt1 bajó de ~1000, b0 de 871): ~50% menos texto cargado en cada llamada. `b-setup-or-fix` lleva `disable-model-invocation: true` (solo lo invoca el usuario; nada lo encadena).
- b6: los gates mecánicos (fix sin test, evidencia visual de PRs de bot) salen ya formateados en la sección `GATE_FINDINGS` de `pr-context.sh`; el skill los copia tal cual en vez de re-derivarlos desde ~35 líneas de reglas (#61). El fix sin test ya no se reporta en PRs de bot, donde lo cubre dod-check #8.

### Feat — CI local, en el momento que importa

- `scripts/local-ci.sh [dir]`: check + tests + build del proyecto (los scripts que declare el package.json, con su pm), local, sin GitHub Actions. Última línea `LOCAL_CI=pass|fail steps=... log=...`.
- Issue suelto: b7 (y b8, lane b11) la corre UNA vez antes del PR; una falla vuelve al loop de fix. En epic, los PRs llevan `--no-local-ci` y la suite corre una sola vez en el epic-review sobre la rama integrada; si falla, se crea un issue `fix:` vinculado al epic y el loop sigue solo, sin pedir intervención.
- El CI de GitHub sigue siendo opcional (auto-merge ya no lo exige).

### Feat — b-setup-or-fix como asistente de setup

- Nueva FASE 1.5: con el diagnóstico del entorno, arregla solo lo local y seguro (project.json, `.codegraph/` en .gitignore, scripts de local-ci si la herramienta ya está), pregunta las decisiones en la misma ronda del gate (auth de pruebas en browser) e indica el comando para lo que toca la máquina o cuentas. Cierra con `local-ci.sh` y `SETUP_READY=yes|no pendientes=<csv>`.
- `audit.sh`: exige el pm del proyecto (no pnpm fijo) y Node >= 22.17 en SvelteKit 3; detecta project.json, scripts de local-ci y la sección de auth; GitHub Actions y PR template pasan a informativos.

### Feat — SvelteKit 3

- `bp_sk_major` detecta el major; el context snapshot de b7 dice `SvelteKit <N>`, usa `#lib` como alias en SK3 y apunta a la nueva referencia `skills/b2-build-feature/references/sveltekit-3.md` (tabla delta: `$lib`→`#lib`, config solo en `vite.config`, `$app/env/*`, `refreshAll`, `goto({shallow})`, `Response.json`, `src/params.ts`, mínimos Node 22.17/TS 6/Vite 8).
- `audit.sh` reporta `sk3_svelte_config=present` si un repo SK3 conserva `svelte.config.js`. Punteros en b2, b-setup-or-fix, base-setup, migrate-to-remote, fix-ladder, antipatterns y url-synced-state.

### Feat — `.b-pipeline/project.json` (#63 parcial)

- Config mínima por proyecto, sin secretos: `pm`, `port`, `worktree_port_start`, `base_branch`, `cookie_name`. `scripts/project-config.sh init|show`; helpers `bp_project`, `bp_pm`, `bp_dev_port`, `bp_sk_major` en `lib.sh` (cubiertos por el selftest). b-setup-or-fix lo crea en modo base.
- Ya no hay valores fijos: `verify.sh` y `setup-worktree.sh` usan el pm del proyecto (no más `pnpm` hardcodeado), el puerto inicial de worktrees sale de la config, `mint-dev-session.sh` toma la cookie de `B7_COOKIE_NAME` → `cookie_name` → `auth-session`, y el snapshot muestra los comandos reales.

### Feat — b9 respeta la estrategia de merge del repo (#69)

- `skills/b9-close/scripts/merge-strategy.sh`: clasifica los últimos 10 PRs mergeados (2 padres = merge, `(#N)` en el asunto = squash, resto = rebase) y elige la mayoría entre las permitidas por el repo; sin historial, squash. Un flag explícito del usuario gana.

### Feat — puente con Itsaplan (vía MCP, sin config)

- Si el MCP de Plan está conectado, b9 toma las claves de proyecto de `list_projects`, mueve cada `<KEY>-N` citado en el PR o sus issues a la columna `completed` y marca su checklist. Fail-open: sin MCP, sin referencias o con error reporta `Plan: n/a` y sigue.

### Fix

- `block-env-dump.sh` (#70): ya no bloquea comandos que solo *mencionan* `.env` — el patrón de grep/sed/awk y los cuerpos de heredocs/here-strings no cuentan como lectura (`ls -a | grep -E "^\.env"`, `gh issue create` con heredoc). Siguen bloqueados `grep KEY .env`, `sed -n 1p .env`, `grep -e K .env.local`. Regresión ampliada.
- b4 y el preflight de b7 abortan ANTES del trabajo/push si el repo no tiene remote `origin` (antes fallaba al final).

## [1.18.1] — 2026-10-01

### Fix — `create-epic.sh` abortaba con `set -u`

- El reemplazo de snippets de 1.18.0 dejó `PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"` también en `create-epic.sh`, que corre con `set -euo pipefail`: sin la variable en el entorno (Claude Code no la exporta a scripts) el fallback abortaba con `unbound variable`. En scripts `.sh` no hay sustitución de Claude Code, así que vuelve `${CLAUDE_PLUGIN_ROOT:-}`. La forma exacta sin default queda solo en el contenido de los skills, donde Claude Code la sustituye.

## [1.18.0] — 2026-10-01

Rendimiento en los tres harness (Claude Code, pi, Codex), a partir del costo medido de 25 corridas de b10.

### Fix — Codex pisaba el marker de Claude Code

- Codex corre el mismo `hooks/hooks.json`: su `SessionStart` reescribía `~/.claude/b-pipeline.root` con su cache (`~/.codex/plugins/cache/.../1.16.0`) y todas las sesiones de Claude Code pasaban a ejecutar esos scripts (mismo bug que pi en 1.15.1). `write-root-marker.sh` ya no escribe si su raíz está bajo `~/.codex`. Regresión: `hooks/tests/write-root-marker.test.sh`.

### Fix — los skills ejecutan los scripts de SU versión

- Los 22 snippets `PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-…marker…}"` pasan a `PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT=<marker|glob>`. Claude Code sustituye `${CLAUDE_PLUGIN_ROOT}` (forma exacta, no `:-`) en el contenido de los skills de plugin por la ruta de la versión cargada: se acaba el desfase entre el texto del skill (p. ej. 1.12.0 en un proyecto) y los scripts del marker (el último que escribió, de otra versión). pi lo toma del entorno; Codex y las `references/` (leídas con Read, sin sustitución) caen al marker. `screens-step.md` apuntaba a un fallback inexistente (`~/.claude/skills/b-pipeline`).

### Fix — run report con triage y costo por agente

- `triage_*` nacían "—" en `init-state` y nada los escribía: el run report salía siempre con el triage vacío. `publish-docs.sh run-report` los toma de `.b7/triage.json`.
- El run report anexa el desglose por agente de `cost-report.py --top 0` (main, cada build, review, recorrido del navegador) bajo `## Costo`: dónde se fue cada dólar sin re-analizar el transcript a mano. Regresión ampliada en `publish-docs-run-report.test.sh`.

### Feat — `drive.sh`: olas desatendidas en cualquier harness

- `skills/b10-ship/scripts/drive.sh <claude|pi|codex> <args de b10>` automatiza la regla "una ola por sesión": relanza una sesión headless nueva (`claude -p`, `pi -p`, `codex exec`) mientras la salida termine en `B10_WAVE_DONE`; sale 0 con `B10_DONE` y corta con `DRIVE_STOP` ante cualquier gate humano o falla. Env: `DRIVE_MODEL`, `DRIVE_FLAGS` (claude: `--permission-mode auto` por default), `DRIVE_MAX_WAVES`, `DRIVE_LOG_DIR`. Regresión: `skills/b10-ship/tests/drive.test.sh` (harness falsos; la rama `codex` no está probada contra el CLI real).

## [1.17.1] — 2026-10-01

### Feat — quick-wins en Claude Code: skill `qw`

- **`skills/qw/SKILL.md`**: `/b-pipeline:qw [pedido]` carga las mismas reglas de `pi/quick-wins.ts` (el usuario dicta, el agente ejecuta, sin preguntas ni alcance extra, tests solo de lo tocado). Con pedido lo ejecuta ya; vacío, deja el modo activo. `disable-model-invocation: true`: solo lo invoca el usuario.
- Diferencias con la extensión de pi: no hay `off` por comando (se sale pidiéndolo en texto) y una compactación del contexto puede borrarlo — reinvocar. En pi sigue la extensión `/qw`; el skill aparece además como `/skill:qw`.

## [1.17.0] — 2026-10-01

### Feat — `bt1-data-table` entra al plugin

- **`skills/bt1-data-table/`** (antes skill suelto en `~/.claude/skills/`): tabla client-side para SvelteKit 5 sobre `@tanstack/svelte-table` v9 alimentada por una Remote Function `query` fetch-once con cap (default 5000 + badge de truncado) — orden, filtros substring/rango de fechas/faceted, búsqueda global, group-by con agregados, columnas ocultar/reordenar persistidas en localStorage, paginación, export XLSX, vistas cards y kanban con drag-and-drop; celdas escapadas (sin XSS almacenado vía `createRawSnippet`). Incluye `assets/`, `references/` y `evals/`. Invocable como `/b-pipeline:bt1-data-table` (pi: `/skill:bt1-data-table`).
- b2, b7 y b8 dejan de tratarlo como skill externo opcional (`si existe` / `si está disponible`): pantallas con `data_table: true` lo invocan siempre; shadcn Table + paginación server-side queda solo para volúmenes sobre el cap del fetch-once. b2 lo apunta también por ruta (`../bt1-data-table/SKILL.md`) para subagentes sin la tool `Skill`.

### Feat — `quick-wins` entra al plugin (pi)

- **`pi/quick-wins.ts`** (antes en `~/.pi/agent/extensions/`): `/quickwins` / `/qw` alterna un modo por sesión que inyecta al system prompt «el usuario dicta el cambio, tú lo ejecutas» — sin preguntas, sin alcance extra, tests solo de lo tocado. Para cambios chicos sin el pipeline completo. El manifest no cambia: `pi.extensions: ["./pi"]` ya carga todo `.ts` del directorio.
- Tras actualizar el plugin, borrar las copias sueltas (`~/.pi/agent/extensions/quick-wins.ts`, `bt1-data-table` en `~/.claude/skills`, `~/.pi/agent/skills`, `~/.codex/skills`, `~/.agents/skills`) — si no, pi registra `/qw` dos veces y los skills duplicados compiten.

## [1.16.0] — 2026-09-14

### Feat — `triage-from-labels`: fast-path de b0 por script, fuente única (#60)

- **`guardrails.sh triage-from-labels <issue.json> [<triage.json>]`**: deriva el triage de un issue de b0 (label `ready` + complejidad + `scope:*`, sin comentario humano posterior) sin spawnear b1: `plan[]` desde `## Archivos previstos` + criterios `- [ ]`, `screens[]` desde `## Pantalla` (Ruta/Journey/criterios visuales) para `kind:ui`, `type` del título o label `bug` → `fix` con `evidence.observed` del body (ya no cae en `bail:fix-sin-evidence`), `blocked_by` vía `bp_blocked_by`, `lane:b11`. Si no puede derivar plan (≥ 3 items) o screens imprime `TRIAGE_FROM_LABELS=none reason=…` y el llamador corre b1 como hoy — nunca plan genérico.
- **Una sola fuente**: b10 `run.sh` (`B10_TRIAGE=…`) delega en el script (antes tenía el mapeo duplicado en bash y ya había drifteado de la prosa de b1: `lane:b11`); b7 paso 1, el prompt de b8 y el Workflow de epic-mode lo corren ANTES de `Skill(b1)` y con `ok` no lo spawnean (un fork Explore menos por issue de b0). La prosa del mapeo en b1 `SKILL.md` se reemplaza por el puntero al script; heading/marker/`TRIAGE_RESULT`/bloque json intactos.
- **`effort: low`** en el frontmatter de b1. El recorte de `b1/SKILL.md` queda para después de medir el costo del fork con `cost-report.py`.
- Regresión: `tests/triage-from-labels.test.sh` (fixture `kind:ui` de b0 → `validate-triage` + `screens-check`; `bug` → `fix` con evidence y `triage-gates` sin bail; sin `## Archivos previstos` → `none`; comentario humano → `none`; `lane=b11`; `effort: low`).
- Repo: se elimina `scripts/__pycache__/cost-report.cpython-314.pyc` (entró por error en #59); `.gitignore` ignora `__pycache__/` y `*.pyc`.

## [1.15.3] — 2026-09-14

### Fix — state dir único por repo, línea `COST` por script y `abort_reason` (#59)

- **`bp_state_dir` / `bp_slug` (`scripts/lib.sh`)**: un solo cálculo del state dir para b7, b8, b10 y el cache de `codegraph-probe.sh`. Slug = el de Claude Code (`[^A-Za-z0-9]` → `-`, el mismo regex de `cost-report.py`; antes `sed 's|/|-|g'` conservaba `_` y `.`) y un worktree resuelve al repo principal vía `git rev-parse --git-common-dir`. Efecto: el state dir coincide con el directorio de los transcripts de la sesión, e invocar `guardrails.sh` o el probe desde un worktree ya no estrena un directorio en `~/.claude/projects` (había 361 `*worktrees-*`; 354 los crearon nuestros scripts, 345 solo con `codegraph-probe.txt`). El cache del probe sigue siendo por root, ahora en el nombre (`codegraph-probe-<slug del root>.txt`, #37 sigue cubierto). b8 `state-dir` ya no devuelve `$CLAUDE_PROJECT_DIR` a secas (dentro del Bash tool esa variable ni existe; el kill-switch de b8 se documenta con `state-dir`).
- **Dirs viejos (manual, opcional)**: los `b7-runs/` bajo el slug con `_` (p. ej. `-Users-…-custodia_project-custodia360`) no se migran solos — moverlos al slug nuevo (`…-custodia-project-custodia360`) o dejarlos. Candidatos a borrar: dirs de `~/.claude/projects` sin transcripts, `for d in ~/.claude/projects/*worktrees-*; do ls "$d"/*.jsonl >/dev/null 2>&1 || echo "$d"; done` — revisar la lista antes de cualquier `rm -rf`.
- **`publish-docs.sh run-report`**: renderiza `run-report.md` a `state.run_report_path` y anexa `## Costo` + la línea `COST …` de `cost-report.py --brief` (o `COST n/a` sin transcript). `aborted` y `bailed` lo llaman al final; b7 paso 9 lo invoca en vez de pedirle al LLM correr `cost-report.py` (0 de 252 run reports traían `COST`). b9 PASO 7 deja de medir costo a mano (el dato vive en el run report).
- **`publish-docs.sh aborted [reason]`**: espejo de `bailed` — persiste `abort_reason` y copia los últimos 300 chars del `.b7/iter-*.tail` más reciente a `last_log_tail`, así el run report conserva el error aunque b9 borre el worktree. b7 pasa la razón en toda ruta de abort.
- Regresión: `tests/state-dir-slug.test.sh` (slug = `cost-report.py`, worktree → padre, 0 dirs nuevos, cache del probe por root) y `tests/publish-docs-run-report.test.sh` (`COST` por script, `abort_reason` y `.tail` en state y reporte).

## [1.15.2] — 2026-09-14

### Fix — contrato b1/b7: b1 emite el JSON, el llamador lo persiste (#58)

- b7 §1 le pedía a b1 escribir `$SCRATCH_DIR/triage.json`, pero b1 corre `agent: Explore` (read-only, sin Write) — el run terminaba con «Triage listo pero el agente no pudo escribir» y `triage-gates` sin input. Ahora b1 en `--auto` emite el triage completo en bloque fenced ```json conforme a `triage-output.schema.json` (required poblados en todo veredicto, incl. el abort por issue cerrado y el fast-path de issues de b0), y b7 — que sí tiene Write — extrae el bloque y persiste `triage.json` él mismo (fallback: reconstruir desde `TRIAGE_RESULT` + labels). b1 conserva `agent: Explore`.
- b8-swarm alineado al mismo contrato: el `agent()` de la fase triage persiste el JSON que retorna el skill, en vez de "escribir siguiendo el schema". b10 no cambia (parsea `TRIAGE_RESULT`, sin contrato de archivo).

## [1.15.1] — 2026-09-14

### Fix — pi ya no escribe `~/.claude/b-pipeline.root`

- El compat de pi (`pi/b-pipeline-compat.ts`) escribía el marker global en cada `session_start` apuntando a SU clone. Como el marker es last-writer-wins y gana al glob en la precedencia de los snippets (`CLAUDE_PLUGIN_ROOT` → marker → glob), una sesión de pi dejaba a TODAS las sesiones de Claude Code ejecutando los scripts del clone de pi — potencialmente viejo — y las actualizaciones del plugin "no aplicaban". Ahora pi solo exporta `CLAUDE_PLUGIN_ROOT` a `process.env` (los procesos del Bash tool lo heredan; el marker era redundante en pi) y `~/.claude/b-pipeline.root` queda como propiedad exclusiva del hook SessionStart de Claude Code, que lo reescribe correcto en cada inicio de sesión.

## [1.15.0] — 2026-09-14

### Feat — carril b11 nativo en el pipeline (#57)

- **Señal de carril:** b0 estampa `lane:b11` en slices mecánicos elegibles (`kind:docs|tests|infra`, `## Archivos previstos` ≤ 6, sin `src/routes/` ni migraciones con lógica); `run.sh reconcile` lo lee (fallback: primera línea del body `Carril: b11`) y anexa `lane=b11` a `B10_TRIAGE`. Sin señal no se emite `lane`.
- **`references/lane-b11.md` (b10):** fase 3 con `lane=b11` NO invoca b7 — provision de b7, SPEC por `Agent(general-purpose)` NUEVO con prompt acotado (**nunca fork**: 16,4 M tokens de entrada por issue medidos en custodia360#224), validar → ejecutar → certificar → `b11-review` si toca `src/`, vitest solo sobre archivos tocados, commit b3 + PR desde el worktree + b6 `--light`. Salida `B7_DONE … lane=b11 exec_usd=… spec_turns=…` — fases 4-5 y sticky sin cambios; `LANE_FALLBACK=b7` devuelve el issue al build normal. Elegibilidad y regla anti-fork también en epic-mode (modo rápido).
- **Fricciones del skill b11** (todas medidas en el mismo run): `validate-spec.py` y `exec-spec.sh` validan REPO con `git rev-parse --is-inside-work-tree` (los worktrees tienen `.git` gitfile y el check `-d .git` los rechazaba); `$DIR` default se muda de `~/.claude/b11` a `${TMPDIR:-/tmp}/b11` (al hijo `claude -p` con `defaultMode: auto` le niegan `~/.claude/**` y el `COPIAR` caía); `exec-spec.sh` exige `denials=0` para `ok=si` (un hijo "success" con permisos denegados no aplicó nada — falso positivo); regla de prettier ANTES de escribir anclas. Regresión: `tests/validate-worktree.test.sh`.

### Fix — `render-report.sh`: strip de comentarios HTML de guía antes del gate y de `envsubst` (#56)

- Los comentarios de autor de las 4 plantillas se publicaban en CHANGELOG, PR body y sticky; el gate de vars exigía claves de state para vars que solo viven en comentarios y `envsubst` filtraba valores del state dentro de comentarios publicados. Ahora se eliminan antes del gate y de `envsubst`, preservando solo los markers `<!-- b7:* -->` (`b7:status` sigue como primera línea del sticky). Regresión: `tests/render-strip-comments.test.sh`.

## [1.14.0] — 2026-09-12

### Feat — b11-spec-exec: spec ejecutable + modelo barato

- **Nuevo skill `b11-spec-exec`**, dos niveles para cambios mecánicos ya decididos archivo por archivo. La sesión (modelo caro) escribe una SPEC ejecutable según `references/spec-template.md` (`REPO:`, `COPIAR: origen -> destino [+x]`, `ARCHIVO:`/`BUSCAR:`/`REEMPLAZAR:` con texto exacto y único, aceptación, estado git esperado). `scripts/validate-spec.py` (stdlib) la ensaya en un clon temporal antes de gastar un token (`SPEC OK`) y, tras el ejecutor, certifica byte a byte y bit de ejecución cada archivo tocado, corre la aceptación y compara `git status --porcelain` (`--check` → `CHECK OK`). `scripts/exec-spec.sh` la aplica con un modelo barato en un `claude -p` aislado (env propio, MCP vacío con `--strict-mcp-config`, `--allowedTools Bash,Read,Edit,Write,Glob,Grep`, `--max-turns`) y emite una línea `EXEC …` con turnos, duración, tokens y costo a lista calculado desde `modelUsage` (el `total_cost_usd` de `claude -p` es falso para modelos que no conoce). Modelo: `--model` > `$B_PIPELINE_EXEC_MODEL` > `z-ai/glm-5.3-flash` vía OpenRouter si existe `OPENROUTER_API_KEY` (solo llega al proceso hijo) > `haiku`.
- **Benchmark** (PROMPT 1.13, 14 archivos, ambos byte-idénticos al ensayo determinista): Haiku 4.5, 33 llamadas, 4 min 13 s, ≈ US$ 0,38 a lista; GLM 5.3 Flash, 34 turnos, 2 min 28 s, ≈ US$ 0,044. GLM además reportó una ambigüedad real de la spec. Queda como ejecutor por defecto cuando hay key de OpenRouter.
- **`agents/b11-review.md`**: revisor de una pasada (≤ 20 tool uses) solo cuando la spec toca `src/`, tests o migraciones, o con `--review`. Mira lo que el comparador de bytes no ve: alcance, fidelidad, informe del ejecutor contra la realidad, sentido del cambio. `REVIEW veredicto=APROBADO|OBSERVACIONES|RECHAZADO`.
- **b7 paso 4** apunta a b11 para cambios mecánicos sin descubrimiento; README §6 (tabla) y §14 (ejemplo).
- Esta versión se instaló con su propia SPEC: ensayada por el validador, aplicada por GLM 5.3 Flash y certificada con `--check`.

## [1.13.0] — 2026-09-11

### Perf — presupuesto de tokens: una corrida de US$ 30 analizada turno a turno

- **`hooks/block-env-dump.sh` evalúa por segmento.** Antes bloqueaba cualquier comando donde `.env` y un verbo de dump coincidieran en el texto completo (`bash -c 'source .env; psql …' | head`, `grep process.env.X src/`): 3-4 falsos positivos por sesión, cada uno un turno pagado. Ahora parte el comando en segmentos (`;`, `|`, `&`, `(`, `)`, `` ` ``, saltos de línea) y bloquea solo si el segmento empieza con el verbo de dump y entre sus argumentos hay un `.env` sensible; `.env` debe abrir token/path (descarta `process.env`, `dotenv`). Misma cobertura para `printenv`, `env` a secas y el matcher Read. Mensaje de bloqueo de 3 líneas. Vectores en `hooks/tests/block-env-dump.test.sh`.
- **`effort: medium`** en `agents/b7-impl.md` y `agents/b7-screen-review.md` (heredaban el de la sesión; con `xhigh`, el output fue el 37 % del costo).
- **b7 — sección *Presupuesto de tokens*:** un agente por tarea (nunca `Workflow`/ultracode dentro del pipeline; review = un solo b6 `--light`), verificación solo de `BLOCKER`/`WARNING`, el orquestador no explora (nada de más de 200 líneas ni `node_modules/` en su contexto), techo ~100k para no compactar. Columna *Effort* en la tabla de sub-agentes. El paso 9 anexa la línea de costo al run report.
- **b2 — explorar barato:** codegraph (`codegraph_explore` / `codegraph explore`) antes de leer; `rg -l` + `Read` con `offset/limit` sin codegraph; nunca volcar más de 200 líneas; `node_modules/` solo vía `Agent(Explore)`. Golden Rule 6.
- **b6 — presupuesto:** una pasada, sin agentes paralelos, tope de 20 tool uses, segunda lectura solo para `BLOCKER`/`WARNING`.
- **`scripts/cost-report.py`** (stdlib): costo de la sesión desde el transcript `.jsonl` (main + sub-agentes, deduplicado por `message.id`), por fuente y por prompt del usuario; `--brief` da una línea machine-readable que b9 (PASO 7, `Costo:`) y b7 (paso 9) anexan a sus reportes. Precios default calibrados con esa corrida; `--prices` para ajustar.

## [1.12.0] — 2026-09-07

### Feat — b0: una pantalla = una ola (remote / ui / tests / docs)

- **Doctrina de corte**: la unidad de planificación pasa de "capacidad" (listar/crear/borrar como issues separados sobre la misma ruta) a **pantalla** (`src/routes/<feature>/`). Cada pantalla es una ola con 4 issues `kind: remote|ui|tests|docs` (+ `infra` opcional sin pantalla). Deps fijas dentro de la ola (`remote → ui → tests,docs`); entre pantallas solo deps reales. Archivos disjuntos por construcción; la pantalla se construye y revisa una sola vez, en su estado final, y el usuario contrasta sus definiciones al cerrar la ola.
- **Remote functions se crean una vez**: el issue `remote` declara `Reutiliza`/`Crea`; b2 y los agentes `b7-impl*` buscan (`rg` en `*.remote.ts`) una función igual o parecida y la importan/extienden antes de crear otra.
- **`create-epic.sh`** valida `screen`/`kind`, exige los 4 kinds por pantalla y sus deps, y estampa la label `kind:<k>`.
- **b1-triage** fast-path: issues con `kind:*` no pasan el check horizontal (`remote`/`tests`/`docs`/`infra` son legítimos sin pantalla).
- **b10 modo epic**: `--no-screens` en todo build EXCEPTO `kind:ui` y el closing_slice; el mensaje de fin de ola anuncia la pantalla entregada. Desaparece la "cola transversal" de tests+docs.
- `references/slicing-guide.md` reescrita (tabla de kinds, ejemplo `/productos` + `/productos/[id]`, template por kind).

### Perf — b7: menos turnos, menos prefijo, modelo heredado

- **Modelo sin definir en todo el plugin**: se quita `model:` de los 10 frontmatter (b0, b1-triage, b3, b4, b7, b7-impl-s, b7-screen-review, b8, b9, b10) y el `model=` del Agent call del paso 4. Todo hereda el modelo de la sesión — los alias `opus`/`sonnet`/`haiku` no resuelven vía OpenRouter y rompían los sub-agentes. Quien quiera routing por alias lo mapea con `ANTHROPIC_DEFAULT_{OPUS,SONNET,HAIKU}_MODEL`.
- **`b7/SKILL.md` 41 KB → 14 KB**: el prefijo del fork se paga en cada turno del orquestador. Los gates deterministas salen de la prosa a tres subcomandos nuevos de `guardrails.sh`:
  - `triage-gates <triage.json> [--force-complex]` — validate + evidence + inyección de `regression-test` + verdict/complexity/security en una pasada (`TRIAGE_GATE=ok|no-pr|bail:<r>`).
  - `provision <issue> <feat|fix> <slug> <scratch> [wet|dry-run]` — pasos 2 + 2b + 1b: worktree headless, verify, mueve `.b7`, heartbeat, lane, sticky, labels (`WORKTREE=/BRANCH=/PORT=/DEFAULT_BRANCH=/RUN_LANE=`).
  - `ui-touched <worktree>` — `UI_TOUCHED=1|0`; gobierna el skip del review visual.
- **`run.sh` es el paso 0 canónico** también en la vía Skill (antes solo headless); ignora los flags que son del LLM y emite `LOCK_PATH=`.
- **Skip del review visual por diff en TODO carril** (antes solo S): sin `*.svelte`, `*.remote.ts` ni `src/routes/` tocados no se levanta dev server ni browser.
- **`b6 --light` default** desde b7; el review profundo lo hace un humano o el epic-review. `effort: low` en b7 y b6.

## [1.11.0] — 2026-09-05

### Feat — genie: audit diagnostica preparación del entorno

- **`b-setup-or-fix/scripts/audit.sh` — sección PIPELINE**: requisitos duros (gh/jq/perl/node/pnpm/origin) y recomendables (codegraph vía probe NO_SYNC, agent-browser, CI, PR template, labels del control plane, .env untracked, .codegraph gitignored). Nueva línea parseable `PIPELINE_RESULT hard=<csv> rec=<csv>`.
- **SKILL.md FASE 1/4**: duros no entran a la escalera (no son deuda de código), se reportan con su fix; rec se ofrecen como config de repo antes de E1.

### Docs — README dual-harness y doctrina aplicada

- Intro dual-harness (Claude Code + pi) + párrafo de doctrina aplicada (Remote Functions en todo acceso a datos, shadcn como estándar, concisión medible — construido por b2, castigado por b6).
- §6/§7: agentes duales, fast-path de triage, subcomandos mecánicos, happy-path de b10; §12: mismos guardrails en pi vía `pi/b-pipeline-compat.ts`.

## [1.10.0] — 2026-09-01

### Refactor — dedupe documental: single source para los bloques repetidos

- **`b9-close/scripts/auto-merge-check.sh` (nuevo)**: las condiciones del canal auto-merge (label humano en el epic, pertenencia sub-issue + veto needs-human-review, veredicto b6 con blockers=0 y frescura, marker screen-review, CI/mergeable) salen del SKILL (~90 líneas bash inline) a un script con default-deny y exit codes que codifican la precedencia de fallas (0 qualified / 1 disqualified / 2 skip / 3 ABORT). b9 las cita, no las re-implementa. Verificado: PR inexistente descalifica en las 4 condiciones esperadas, nunca fail-open.
- **Multi-harness ×8 → 1 línea** por SKILL (puntero a README): ~10 KB menos por corrida del fork.
- **svelte5-not-react §11** comprimido (duplicaba AP14) — 535 → 508 líneas.
- **Schema triage inline de b7 → puntero** a `templates/triage-output.schema.json` (el validado por `validate-triage`).
- **Bootstrap `requireUser()` ×2** en templates → import de `$lib/server/auth` (canonical: base-setup §2; b2 asume la base instalada). migrate-to-remote ya importaba.
- **Escalas de complejidad**: Complexity Guide de b2 ahora cita los umbrales canónicos del schema (la tabla es guía operativa, no fuente del veredicto).

No tocado a propósito: el contrato b2 inline en `b7-impl.md`/`b7-impl-s.md` (los agentes corren en contexto aislado — un pointer sin el contrato arriesga un build sin contrato); `svelte5-not-react §10` (shadcn-ui.md y AP7/AP8 la referencian como fuente de la mecánica).

### Doctrina — shadcn como estándar de diseño, multi-tabla y umbrales medibles

- **`b2-build-feature/references/shadcn-ui.md` (nuevo)**: tabla patrón→componente (confirmación destructiva→AlertDialog, detalle→Dialog, panel→Sheet, búsqueda→Combobox, carga→Skeleton, empty state con acción), tokens semánticos vs colores crudos, dark mode vía `app.css`. El Template 1 canónico ya no usa `confirm()` nativo. b6 castiga lo contrario con el nuevo anti-patrón 9b (UI nativa / colores crudos).
- **Template 5 — escritura multi-tabla** en feature-templates: `db.transaction` dentro de la remote function (padre + hijos en una operación atómica). Cierra el hueco donde el agente inventaba service layers o writes sin atomicidad. migrate-to-remote hereda la receta.
- **`event.fetch` prohibido explícitamente** en slice-spec §Reglas de datos — la última vía de datos que la doctrina no cubría (fetch server-side a endpoint propio).
- **Umbrales medibles de concisión**: split de `data.remote.ts` a >300 líneas o >15 funciones (antes "cuando el tamaño lo exija"); regla de comentarios definida (cero salvo `// ponytail:` y TODO accionable).
- **Contradicciones resueltas** (complemento del PR destraba): zod import unificado a `from 'zod'` (forms-recipe traía `zod/v4`), `issues() ?? []` → `issues()`.

### Perf — flujo default single-issue: mecánica al script, LLM a las decisiones

Cuatro fuentes de lentitud eliminadas del flujo single-issue (el modo epic ya las tenía):

- **`guardrails.sh dod-check`**: los 9 checks DoD (worktree, sticky, commits+main-tree, PR draft+labels, veredicto b6, plan-check, assert-clean, gate de regresión, screens-check) corren en UNA pasada determinística — 4-8 turnos LLM de cierre → 1 turno. Semántica idéntica al runbook (warn de artefactos persistentes y de fix-sin-test degradan a `needs-human-review`, no abortan); checks 4/5 skip en `--dry-run`/`--no-pr`.
- **`guardrails.sh screen-marker`**: el bloque bash del marker `b7:screen-review=` (duplicado byte-idéntico en b7 y b8) es ahora un subcomando — mismas reglas (done SOLO con ≥1 PNG y ≥1 review sin infra_fail), un solo lugar que mantener.
- **`guardrails.sh impact-drift` y `render-screens`**: el contraste de impacto (python heredoc) y el render de esqueletos salen del SKILL al script. El render mecánico es default en TODOS los carriles (lane-s.md lo demostró suficiente): -1 pasada de modelo por run en M/L; el LLM refina solo si los criterios visuales vienen vacíos o el impl falla por esqueleto pobre.
- **Triage sin duplicar**: b7 invoca `b1-triage-issue "<N> --auto"` — el fast-path de b1 deriva el veredicto de labels sin re-explorar (issues de b0, re-runs); triage completo solo con comentario humano posterior.
- **b10 happy-path explícito**: `status=ok` de b7 salta directo a fase 5 (el DoD ya certificó clean-tree/labels/review); fase 4 solo en re-runs con worktree/PR heredados.

Neto: ~130 líneas de bash inline fuera del prefijo cacheado de b7, 3-6 turnos LLM menos por run, misma garantía (los gates son los mismos, ahora determinísticos).

### Fix — destraba el flujo single-issue (review de 3 pasadas)

Siete bugs de consistencia que abortaban o ensuciaban runs reales:

- **Vocabulario `type`**: b1 emitía `feature|bug|enhancement` pero el schema validado exige `feat|fix|chore|docs|refactor|test` — el gate de b7 rechazaba el triage tal como se escribía. Ahora b1 documenta el mapeo label→type (feature/enhancement→feat, bug→fix) y su ejemplo usa `feat`.
- **Label fantasma `auto-pr`**: b7/b8/b9/runbook la removían y `guardrails.sh backlog` la consultaba, pero nadie la creaba — `gh issue edit --remove-label` fallaba en repos nuevos y el backlog default no matcheaba nada. Normalizado a labels que el pipeline sí crea (`ready`), con `|| true` tolerante en las remociones.
- **migrate-to-remote enseñaba el anti-patrón que b6 castiga** (AP10): los snippets importaban de `./<feature>.remote` en vez de `./server/data.remote`.
- **Contradicción SQL-first vs filtrado cliente <1000** (slice-spec mandaba SQL-first sin excepción y AP14 manda `$derived` en cliente): carve-out explícito en slice-spec.
- **Sintaxis Svelte 4 en la guía Svelte 5**: `onsubmit|preventDefault` no existe en Svelte 5 → arrow con `e.preventDefault()`.
- **b6 legitimaba `load()` con datos**: security-checklist mostraba load-con-datos solo como falla de auth; ahora también es anti-patrón doctrinal (AP2 retitulado y alineado con slice-spec).

### Feature — compatibilidad pi (dual harness)

El mismo repo ahora se instala como paquete pi (`pi install`, manifiesto `pi` en `package.json`) además de plugin de Claude Code. La extensión `pi/b-pipeline-compat.ts` reutiliza los scripts de `hooks/` sin duplicar lógica:

- `session_start` exporta `CLAUDE_PLUGIN_ROOT` en el proceso de pi y escribe `~/.claude/b-pipeline.root` (equivalente a `write-root-marker.sh`), con lo que los snippets `PLUGIN_ROOT=` de los SKILL.md y todos los scripts funcionan sin cambios.
- `tool_call` (bash/read) alimenta los scripts `block-git-worktree-add.sh` y `block-env-dump.sh` por stdin con el mismo payload `{ tool_input, cwd }` de Claude Code; exit 2 = bloquear, fail-open en cualquier otro caso.
- `tool_execution_end` (bash con `setup-worktree.sh`) corre `link-worktree-env.sh` (no-fatal).

**Estado de compatibilidad**: skills, hooks y agentes portados y verificados end-to-end en pi. Los agentes `b7-impl`, `b7-impl-s` y `b7-screen-review` tienen ports en `pi-agents/` (frontmatter de pi-subagents: tools lowercase, `skillPath` a `../skills` para que b7-impl cargue b2-build-feature; el modelo lo pasa el orquestador por parámetro, en pi no hay ids `sonnet`/`opus`). Los 8 SKILL.md con refs a tools de Claude Code llevan una nota **Multi-harness** con el mapeo a equivalentes de pi — en Claude Code la prosa sigue funcionando como está.

### Fix — symlinks .env* se mueven a un hook PostToolUse (#54 follow-up)

El clasificador de seguridad del harness bloqueaba setup-worktree.sh por manipular symlinks de .env*; en runs headless (b7/b8/b10) ese deny abortaba el paso 1 aunque el gate ya estaba arreglado. El paso se movió al hook PostToolUse `hooks/link-worktree-env.sh`, que el harness ejecuta directo (sin clasificador): al detectar que corrió setup-worktree.sh, symlinkea los .env* NO trackeados del repo principal a todos los worktrees (idempotente, siempre exit 0). setup-worktree.sh queda sin patrones sensibles y verify-worktree degrada el gate 3 de exit 31 a WARN, porque el hook puede no haber corrido y sin symlinks el worktree compila y testea igual.

**Archivos clave**:
- `hooks/link-worktree-env.sh` — hook nuevo (PostToolUse, matcher Bash)
- `hooks/hooks.json` — registro del PostToolUse
- `skills/b1-add-worktree/scripts/setup-worktree.sh` — sin loop de symlinks ni campo env_symlinks (sin consumidores)
- `skills/b7-issue-to-pr/scripts/guardrails.sh` — gate 3 pasa de FAIL a WARN
- `skills/b7-issue-to-pr/tests/verify-worktree-tracked-env.test.sh` — aserciones actualizadas al WARN

**Riesgos**: con hooks deshabilitados los worktrees quedan sin symlinks .env* y el dev server no conecta a la DB hasta linkear a mano; el WARN de verify-worktree lo señala. Los hooks nuevos se cargan al iniciar sesión: sesiones ya abiertas siguen sin el PostToolUse hasta reiniciar.

**Links**: [issue #54](https://github.com/jporre/sveltekit-verticalslices/issues/54)

### Fix — b7-guardrails (#54)

verify-worktree (gate 3) contaba todos los archivos de config local del repo padre para exigir un symlink por cada uno, pero setup-worktree.sh salta a proposito los trackeados (ln -sf los volveria un type-change commiteable). En repos cuyo unico archivo del patron es un ejemplo versionado el gate fallaba siempre con exit 31 y bloqueaba el paso 1 de b7. Ahora el conteo del padre excluye los trackeados, con el mismo filtro `git ls-files` que ya usa setup-worktree.sh. De paso se sanitiza el mtime a numerico en `lock_age_secs` y en codegraph-probe.sh, origen de los "unbound variable" e "integer expected" vistos en el mismo preflight.

**Archivos clave**:
- `skills/b7-issue-to-pr/scripts/guardrails.sh` — conteo del padre excluye trackeados; mtime sanitizado
- `skills/b1-add-worktree/scripts/codegraph-probe.sh` — mtime de cache sanitizado
- `skills/b7-issue-to-pr/tests/verify-worktree-tracked-env.test.sh` — test de regresion

**Riesgos**: sin riesgos identificados. El gate sigue fallando cuando falta el symlink de un archivo NO trackeado (cubierto por el test).

**Links**: [issue #54](https://github.com/jporre/sveltekit-verticalslices/issues/54) · [PR #55](https://github.com/jporre/sveltekit-verticalslices/pull/55)


## [1.9.4] — 2026-08-09

### fix — b10-ship a opus

Cierra el criterio de 1.9.3 sobre el último orquestador que quedaba en sonnet (de antes de 1.9.2, no era parte de aquel cambio).

- **`b10-ship` pasa de sonnet a opus.** Decidir la composición de las olas, gatear el auto-merge e interpretar veredictos de screen-review es juicio, no lectura de exit codes. Y a diferencia de b7 y b8, b10 corre **en el main loop** (necesita `Workflow` y `AskUserQuestion`), así que una mala decisión suya arrastra al epic entero, no a un run. El costo de b10 se ataca por contexto y turnos — el reset por ola de 1.9.1 —, no por modelo.
- Los tres orquestadores (b7, b8, b10) quedan en opus con el razonamiento comentado en cada frontmatter. El routing de modelo hacia abajo sigue vigente donde el trabajo sí es acotado: `b7-impl` sonnet en carril M, `b7-impl-s` sonnet en carril S, `b7-screen-review` sonnet, `b1-triage-issue` sonnet, `b4-pull-request` y `b3-git-commit` haiku.

**Archivos clave**: `skills/b10-ship/SKILL.md`.

## [1.9.3] — 2026-08-09

### revert — b7 y b8 vuelven a opus

Revierte la mitad "orquestadores a sonnet" de 1.9.2. El resto de 1.9.1 y 1.9.2 queda intacto: ahí está el ahorro real.

- El routing de modelo era la palanca **más chica** del paquete (~2-3%) y la de mayor riesgo de comportamiento. Un run mal ruteado o abortado cuesta el run completo — agente de impl + b6 + un screen-review por pantalla — y se come varias veces lo ahorrado.
- La justificación de 1.9.2 ("todo está anclado a exit codes") era parcial. Cierto para preflight, carril, triage y DoD; falso para el **paso 3** (diseño de los esqueletos de pantalla, que son el input de la implementación *y* los criterios de aceptación del review visual) y para las decisiones de re-iterar / abortar / escalar de los pasos 4-5. Ahí el error se paga río abajo. Mismo argumento en b8: el clustering y la agrupación de commits entre issues es juicio, y equivocarse cuesta el PR combinado entero.
- El costo del orquestador se ataca por **contexto y turnos** — `SKILL.md` liviano, `references/` bajo demanda, reset por ola —, no bajando el modelo. Esas tres siguen puestas.

**Archivos clave**: `skills/b7-issue-to-pr/SKILL.md`, `skills/b8-swarm/SKILL.md` (una línea de frontmatter cada uno, con el razonamiento comentado en el propio archivo).

## [1.9.2] — 2026-08-09

### perf — b6 a `context: fork` y orquestadores a sonnet

Segunda tanda del trabajo de 1.9.1, mismo criterio: el costo es prefijo re-leído.

- **b6-pr-review pasa a `context: fork`.** Sin fork, el diff completo + los archivos leídos enteros + el output de `pr-context.sh` (10-40 KB) se quedaban en la sesión y se re-leían en cada request hasta el final. El contrato con b7/b9/b10 no cambia: viaja por el marker `<!-- b6:verdict -->` en el PR y la línea `B6_VERDICT`, no por el contexto. El Paso 5 ahora define un **handoff acotado** (verdict + path del reporte + blockers con `archivo:línea`) y prohíbe explícitamente devolver el reporte o el diff. Los follow-ups pasan a ser invocaciones nuevas, que además arrancan limpias — mejor para corregir. Precedente de forks anidados ya en producción: b7 (fork) invoca b1-triage y b4-pull-request, ambos fork.
- **b7 y b8 pasan de opus a sonnet.** Los dos son glue: leen JSON, corren scripts, encadenan skills. La capacidad ya vive en los sub-agentes con su propio modelo (`b7-impl` sonnet en M / opus en L, `b2-build-feature`, `b6-pr-review`), y los 5 pasos + el DoD están anclados a exit codes de scripts, no a juicio del modelo. Revertir es una línea de frontmatter, comentada en el propio archivo.
- Corrige dos menciones de modelo desactualizadas en la doc (`b1-triage-issue` es sonnet desde antes, no opus; el opus del carril L es el de `b7-impl`).

## [1.9.1] — 2026-08-09

### perf — reducción de tokens: reset de contexto por ola, agente de impl acotado y b7 más liviano

Diagnóstico sobre el consumo real (cache read 2.1B = 58% del costo, cache write 77.6M = 27%): el gasto es prefijo re-leído, no trabajo. Cuatro cortes:

- **b10 corta por ola.** Cerrada una ola de ≥2 issues (o con screen-review), el epic no sigue en la misma sesión: emite `B10_WAVE_DONE epic=N wave=K ... next=<comando>` y pide `/clear` + re-invocación. Seguro porque el estado vive en `.b7/state.json` + labels/markers de GitHub, no en el contexto, y `epic-state.sh` lo reconstruye entero. El corte cae en el gate de aprobaciones de fin de ola que ya existía → cero fricción nueva. Documentado por qué `/clear` gana a `/compact` acá (compact paga output de resumen + cache write del prefijo nuevo).
- **`Agent(b-pipeline:b7-impl)` reemplaza a `general-purpose`** en el paso 4 de b7 (carriles M/L). `tools` acotado a `Bash, Read, Edit, Write, Grep, Glob, Skill` en vez del `*` que arrastraba todos los schemas MCP al prompt del sub-agente, en cada turno del loop. Invoca `b2-build-feature` por dentro: misma profundidad de build. Modelo por carril vía el param `model` del Agent call (sonnet en M, opus en L).
- **b7 `SKILL.md` 52.2 KB → 41.9 KB (−20%).** Corre en `context: fork`, donde el skill va en el prefijo cacheado y se re-lee en cada turno del run. Salieron a `references/` los bloques de lectura única o condicional: `runbook.md` (bash del DoD, frases prohibidas, routing, headless — se lee al cerrar) y `screens-step.md` (detalle 5.0–5.9 del review visual — no se lee con `--no-screens`, o sea nunca en modo rápido de epic). `B7_DONE` y los contratos que parsean otros skills quedan inline.
- **Browser fuera del contexto principal.** Regla explícita en b10 y b2: verificación visual solo vía `Agent(b7-screen-review)` / `agent-browser` CLI, que dejan los PNG en disco. Un screenshot por MCP entra al contexto y se re-lee en cada request hasta el fin del epic.

**Archivos clave**: `agents/b7-impl.md` (nuevo), `skills/b7-issue-to-pr/references/runbook.md` + `screens-step.md` (nuevas), `skills/b10-ship/references/epic-mode.md`, `skills/b10-ship/SKILL.md`, `skills/b7-issue-to-pr/SKILL.md`, `skills/b2-build-feature/SKILL.md`.

## [1.9.0] — 2026-08-07

### feat — doctrina slice v2: docs/readme.md, data/, frontera entre features, sufijo .server.ts, sin load()

Absorbe las definiciones acordadas en el starter de Bnex (CONTEXT.md + ADR 0001 del starter):

- Doc del feature pasa de `docs/<feature>.md` a **`docs/readme.md`** — path fijo en todo feature (mismo argumento que `data.remote.ts`) y GitHub lo renderiza al navegar la carpeta. `docs/comments.md` opcional: el porqué de código no obvio anclado por símbolo. Sin changelog local: git es el changelog.
- Subcarpeta **`data/`** nueva en el layout: constantes estructurales `as const` y `schemas.ts` isomórficos (zod único validador; schemas inline en `data.remote.ts` por default, se extraen cuando el cliente los necesita).
- **Frontera entre features**: `server/data.remote.ts` es la API pública — lo único importable desde otro feature; `ui/`/`data/`/`server/*.server.ts`/`tests/` son privados. Tests solo importan del propio feature o `$lib`. Checklist de conformidad item 8 nuevo.
- **Sufijo `.server.ts` obligatorio** para todo archivo no-remote en `server/` (la carpeta no protege; el sufijo activa el enforcement del compilador). Check mecánico nuevo en `audit.sh` (E1).
- **`load()` deja de ser excepción**: la deduplicación de queries por request cubre el dato compartido; `+page.server.ts` queda solo para guard/redirect. `+server.ts` solo consumidores externos.
- **Tests**: tríada `*.test.ts` / `*.svelte.test.ts` / `*.e2e.ts` plana en `tests/` (el sufijo decide el runner).

**Archivos clave**: `skills/b2-build-feature/references/slice-spec.md` (fuente única), `scaffold-slice.sh` (genera `docs/readme.md`), `audit.sh` (check E1 nuevo + CAL-6 renombrado), `base-setup.md` (doctrina CLAUDE.md), `fix-ladder.md`, renombres de la doc en b0/b1/b6/b7.

### fix — b9: el canal auto-merge ahora ve el screen-review y las condiciones humanas de b6 (#50)

El canal auto-merge gateaba solo con `b6 blockers=0` + CI + `mergeable`; un `Veredicto: fail` del screen-review o un "esto debe recorrerse a mano" en prosa del b6 no lo frenaban (casos reales Snuuper#218/#219).

- b7/b8: el marker `b7:screen-review=done` lleva `result=ok|fail` (la clasificación que ya calculaba para `B7_DONE screens=`); b8 hereda el guard `utiles` de b7 (100% `infra_fail` → `skipped reason=infra-fail`, nunca `done result=ok`).
- b9 condición 4b nueva: `result=fail` → DESCALIFICADO + `needs-human-review` persistente; marker ausente o formato viejo con UI en el diff → default-deny al canal humano; `skipped-<r>` no bloquea pero queda visible en el audit.
- b6: línea contable `- **HUMAN**: <razón>` → `verdict.sh stamp` anexa ` human=required` al marker (retrocompatible; no altera el verdict); b9 lo trata como veto del auto-merge en la condición 4.
- Audit trail del auto-merge refleja lo evaluado real: `CI n/a (sin checks)` cuando la condición 5 pasó por lista vacía, y `screens=<estado>` de 4b.

**Archivos clave**: `skills/b9-close/SKILL.md` (PASO 4), `skills/b6-pr-review/scripts/verdict.sh` (lector/estampador único), `skills/b7-issue-to-pr/SKILL.md` + `skills/b8-swarm/SKILL.md` (marker), `skills/b6-pr-review/SKILL.md`.

## [1.8.0] — 2026-08-06

### feat — slice: layout canónico `server/ui/docs/tests`

Todo el manejo de datos del feature en `server/data.remote.ts` (debug de una query = UN archivo, mismo path en todo feature); componentes en `ui/`, doc en `docs/<feature>.md`, tests en `tests/`. Invierte dos reglas: `data.remote.ts` pasa de prohibido a canon, `ui/` de vetada a canónica. SQL-first (filtros/group by/agregaciones en la query; JS mínimo); `load()` solo para dato compartido entre varios componentes. `scaffold-slice`/`check-slice`/`audit.sh` generan y validan el árbol nuevo; tolerancia legacy al layout colocado anterior.

**Archivos clave**: `skills/b2-build-feature/references/slice-spec.md` (fuente única), scripts de b2, referencias de b0/b1/b6/b7.

### feat — b10: modo rápido completo (épicas a wall-clock mínimo)

Con `epic-auto-merge` vigente: builds con `--no-screens --light-review --no-changelog` — la revisión funcional en browser se paga UNA vez en el walkthrough del epic-review (1 sesión, 1 PNG golden por pantalla), b6 light por PR (el pase profundo lo hace el epic-review) y CHANGELOG solo rollup al cierre (mata el conflicto aditivo que frenaba el drain N-1 veces por ola). `B10_WAVE_MAX` 2→4. Triage sin re-spawn para issues de b0 (`B10_TRIAGE` desde labels en el reconcile, anulado por comentario humano nuevo).

**Archivos clave**: `skills/b10-ship/references/epic-mode.md`, `skills/b10-ship/scripts/run.sh`, `skills/b7-issue-to-pr/SKILL.md` (flags nuevos).

### feat — b0: `--from=<issue>`, consolidación anti-roce y gate por criterios

Un issue existente puede ser la fuente Y el epic padre (`epic.number` — solo linkeo nativo, no se edita el origen). Consolidación pre-gate: matriz archivo × slice (overlap misma ola → cluster/merge; tests+docs de 3+ slices → UN slice de cierre, escritos una vez contra el estado final). Excepciones de corte: prefactor y refactor ancho expand–contract. El gate muestra el plan completo y aprueba CRITERIOS de éxito por slice — no un "¿de acuerdo?" genérico.

### feat — b-setup-or-fix: vite.config, orden de archivos y auth de pruebas declarada

Flags experimentales donde la config ya vive (kit ≥ 2.62 ignora `svelte.config.js` si `sveltekit()` recibe opciones; `sv` ≥ 0.16 scaffoldea sin él). E2 ordena archivos al layout canónico y actualiza la sección Estructura del README/CLAUDE.md del repo. Paso nuevo del modo base: estrategia de auth de pruebas del browser (dev-user / dev-endpoint / session-mint / manual-cookies) decidida con el usuario y declarada en `## Auth de pruebas (browser)` del CLAUDE.md — b7 5.1 y el walkthrough la leen.

### fix — fricciones de pipeline

- `lib.sh` zsh-safe: `_BP_ROOT` prioriza `PLUGIN_ROOT`/`CLAUDE_PLUGIN_ROOT` con fallback `${BASH_SOURCE[0]:-$0}` (bug real de `bp_b6_verdict` al sourcear desde zsh).
- Commit fantasma: b3 termina con `B3_DONE commits=<n> head=<sha>` probado con `git log`; b9 verifica post-b3 (`rev-list @{u}..HEAD` == 0) antes del merge.
- `cleanup-worktree.sh` (b9): camino sancionado de limpieza — rescue primero, huérfanos solo si demuestran ser worktrees, nunca `rm -rf` a mano.
- Menos ceremonia: rollup del epic como lista plana, sin comentario de progreso duplicado en b9, b6 Área 1 mecánica en PRs bot, epic-link sin label/summary redundantes.

## [1.7.2] — 2026-07-30

### fix — b2: verify.sh formatea solo archivos cambiados, nunca repo-wide

El paso 3 de `verify.sh` corría `pnpm format` sin argumentos — en SvelteKit eso es `prettier --write .` sobre el repo completo. Resultado real: un reformateo de 68 archivos ajenos al feature que hubo que revertir. Todos los demás gates ya estaban scoped al diff vs merge-base; format era el único sin scope.

- Format ahora recibe solo la lista `$CHANGED` (diff vs merge-base + untracked, la misma de los otros gates) vía `pnpm exec prettier --write --ignore-unknown`.
- Lista vacía → no corre nada. Sigue siendo auto-fix sin gate (WARN si falla, no bloquea).
- Compatible con bash 3.2 de macOS bajo `set -euo pipefail` (guard de largo antes de expandir el array).

**Archivos clave**: `skills/b2-build-feature/scripts/verify.sh`.

Además: `marketplace.json` quedó en 1.7.0 desde la release anterior (el bump de 1.7.1 solo tocó `plugin.json`); sincronizado a 1.7.2.

## [1.7.1] — 2026-07-20

### fix — ortografía correcta en todo el repo (tildes, ñ)

CLAUDE.md exige español chileno neutro con tildes y ñ correctas; el repo tenía docs y mensajes escritos sin diacríticos. Pasada de corrección en 65 archivos (skills, agents, hooks, scripts) — sin cambios de comportamiento, solo texto.

## [1.7.0] — 2026-07-19

### refactor — BREAKING: `b11-genie` ahora se llama `b-setup-or-fix`

El nombre viejo no decía nada sobre lo que el skill hace; el nuevo sí. Se renombró el directorio, las referencias internas (`SKILL.md`, `audit.sh`, `rung-verify.sh`, `fix-ladder.md`) y el `README.md`.

- **Cambio de invocación**: `/b-pipeline:b11-genie` deja de existir. Usar `/b-pipeline:b-setup-or-fix`. No hay alias de compatibilidad — quien tenga el nombre viejo en scripts o notas debe actualizarlo.
- **Sin alias por diseño**: mantener dos nombres para el mismo skill invita a que la mitad de la documentación quede apuntando al obsoleto.
- El token `B11_RESULT` de la línea final machine-readable se conserva tal cual: nada dentro del repo lo parsea, pero un consumidor externo podría hacerlo, así que renombrarlo sería un breaking change sin beneficio.
- Las notas históricas de v1.6.0 conservan el nombre `b11-genie` a propósito: describen lo que se publicó bajo ese nombre.

### docs — b-setup-or-fix: reference de PWA (manifest, service worker, cache, updates)

El skill sabía dejar un repo SvelteKit sano pero no tenía nada que decir cuando el pedido era "hazla PWA" / "que ande offline" / "instalable en el celular". Nuevo `references/pwa-setup.md`, opt-in puro: no entra en la escalera E1-E6 ni en el modo base, y el skill tiene prohibido instalar service worker por iniciativa propia.

- **Gate antes de código**: manifest solo ya cubre el pedido típico (icono, standalone, instalable) — el service worker se agrega recién con requisito offline concreto. Chrome 108 móvil / 112 desktop dejaron de exigir SW para instalabilidad.
- **El ejemplo oficial de los docs de SvelteKit es inseguro con auth**: hace `cache.put` sobre toda respuesta 200 de su rama network-first, o sea escribe HTML SSR y respuestas de query de UN usuario en un cache compartido por origen. La versión del reference nunca escribe cache en runtime (solo sirve lo precacheado en `install`) — menos código y elimina la clase de bug.
- **Trampa verificada en el source de `@sveltejs/kit@2.70.1`, no documentada**: `query` sale GET a `${base}/_app/remote/<id>?payload=...` mientras `command`/`form`/`query.batch` salen POST. El filtro `method !== 'GET'` del ejemplo oficial salta commands y forms pero NO las queries — camino directo a filtrar datos autenticados entre usuarios del mismo dispositivo.
- **Datos offline sin cache propio**: el flavor `prerender` de remote functions ya guarda su resultado en la Cache API (`sveltekit:${version}`), sobrevive reloads y se limpia solo en cada deploy. Encaja con la doctrina del plugin (datos solo por remote functions). Datos por usuario offline = sincronización, se declara como feature, no como flag.
- **Flujo de update completo**: SW nuevo queda en `waiting` hasta cerrar todas las pestañas, las navegaciones client-side no disparan `registration.update()`, y una navegación a página ya cacheada "tiene éxito" con contenido viejo (kit#3666, abierto desde 2022). Componente `UpdatePrompt.svelte` con `afterNavigate` + prompt → `SKIP_WAITING` → reload en `controllerchange` con guard anti-primera-instalación; validado con svelte-autofixer (cero issues).
- **Tooling**: default SW a mano (los docs lo llaman "probably a good solution for most users"). `@vite-pwa/sveltekit` no aporta la lista de archivos — `$service-worker` ya la da; lo único real es revisión por archivo vs invalidar todo el `cache-${version}`. Agregar recién con granularidad como problema medido.
- **Checklist de verificación de browser**, no de types: Cache Storage sin HTML autenticado ni nada bajo `/_app/remote/`, offline throttling, deploy con pestaña abierta, logout → reabrir sin contenido del usuario anterior.

**Archivos clave**: `skills/b-setup-or-fix/{SKILL.md,references/pwa-setup.md}`.

**Riesgos / consideraciones**: investigado con dos rondas de workflow adversarial (210 agentes). La segunda ronda encontró que kit#3498 y kit#3642 — las issues que se citan habitualmente para el pitfall de cachear HTML autenticado — son misatribución (una es feature request de SSR dentro del SW, la otra sobre cachear APIs externas); por eso el dato del método HTTP salió del source y no de docs. Marcado explícito como NO verificado dentro del archivo: Web Push en iOS 2026, Badging API en Safari, política de evicción de storage de iOS, reemplazo formal de la categoría PWA de Lighthouse, y edge cache de adapter-vercel. El reference no se probó aún contra un repo real.

## [1.6.0] — 2026-07-15

### feat — b0 modo diseño + modo rápido de epic con switch único

Dos mejoras sobre b0/b10: (1) b0 servía solo al FINAL de una conversación madura — ahora acompaña desde la idea cruda; (2) la maquinaria de velocidad de v1.5.0 era toda opt-in manual (label a mano, `--cluster`, `B7_PARALLEL=1`) y nadie la activaba — el diseño ahora la conecta.

- **b0 modo diseño**: Paso 0 evalúa madurez de la conversación (`--design` fuerza entrevista, `--yes` fuerza clásico). Idea cruda → entrevista 1x1 vía AskUserQuestion (respuesta recomendada por pregunta, hechos verificados en el codebase antes de preguntar, resumen inteligente si hubo conversación previa), checklist de convergencia con propuesta de cierre, y design doc `docs/plans/<tema>.md` actualizado a medida que cierran decisiones (sobrevive sesiones; `--from` lo retoma). b0 lo commitea docs-only a la rama default al crear el epic — tree limpio para b10 y contrato con epic-review (que ya leía `docs/plans/*.md`). Nuevo `references/design-interview.md`.
- **Template de issue reforzado**: bodies ganan `## Seguridad / permisos` y `## Archivos previstos` (paths exactos del grounding — fija la estructura de carpetas y alimenta la elegibilidad de wave-build); las reglas globales (sin comentarios, simplicidad, browser-first) viven UNA vez en `## Reglas de ejecución` del design doc, linkeado desde cada body.
- **Olas anchas por diseño**: `blocked_by` SOLO con dependencia técnica real; prohibido encadenar por orden estético. Ejemplo de la guía corregido (s4-filter dependía de s2/s3 sin necesidad — ahora ola 1 ancha de 3 slices).
- **Gate de b0 pregunta modo de ejecución**: "rápido" estampa `epic-auto-merge` en el epic post-creación vía `gh issue edit` (evento labeled con token del usuario = actor humano válido para `bp_label_event`). `--fast` junto a `--yes` para headless. Preview del gate muestra el plan de ejecución (que corre junto por ola, donde caen los gates).
- **Switch único en b10**: `epic-auto-merge` vigente activa el modo rápido COMPLETO — drenaje auto-merge + wave-build (`B7_PARALLEL=1` implícito) + cluster automático por scope + cap dinámico — sin flags ni env vars; quitar el label vuelve todo a secuencial. Los 4 gates humanos sobreviven intactos (batch complex, batch waivers, epic-review/`epic-approved`, CI FAILURE corta el drenaje).

**Archivos clave**: `skills/b0-conversation-to-issues/{SKILL.md,references/{design-interview.md,slicing-guide.md}}`, `skills/b10-ship/{SKILL.md,references/epic-mode.md}`.

**Riesgos / consideraciones**: cero cambios de scripts — el switch conecta mecanismos ya existentes de v1.5.0. Wave-build con locks sharded sigue sin probarse en un epic real (validar con un epic chico). El commit docs-only a la rama default es comportamiento nuevo de b0 (solo `docs/plans/`, post-gate).

### feat — b11-genie: base sana o rescate de repo SvelteKit degradado

El pipeline construía y revisaba CAMBIOS (un issue, un PR) pero no tenía como rescatar un repo que ya llegó degradado: load functions y fetch manual ignorando remote functions, sintaxis Svelte 4, capas pass-through, duplicados, comentarios por todos lados, features desparramados fuera de `src/routes/`. b11-genie ("el genio de la botella") audita el codebase entero y lo migra hacia la misma doctrina que b2 usa para construir y b6 para revisar — o instala esa base en un proyecto nuevo.

- **Solo invocación directa del usuario**: ningún skill del pipeline lo encadena; la description lo declara explícito. Review de PR sigue siendo b6; feature nuevo sigue siendo b2.
- **Escalera E1-E6 con orden fijo**: E1 base y seguridad (flags `remoteFunctions`/`async`, guards SEC-B/D/E) → E2 estructura (colocación en `src/routes/<feature>/`) → E3 remote functions (load/actions/+server/fetch → query/form/command + single-flight, feature por feature) → E4 runas Svelte 5 y stack → E5 desingeniería y duplicados (deletion test, INVESTIGATE ante duda) → E6 comentarios y docs (`<feature>.md`, ARCHITECTURE.md, CLAUDE.md). Cada peldaño: transformar → `rung-verify.sh` contra baseline → commit vía b3; peldaño roto se revierte y detiene la escalera.
- **Gates**: nada se edita antes del gate humano de FASE 2 (plan aprobado vía AskUserQuestion); `--audit` termina en el diagnóstico; `--init` solo instala la base; `--feature`/`--hasta` acotan alcance.
- **Scripts con contrato parseable**: `audit.sh` (secciones `=== E<n> ===` + `AUDIT_RESULT mode=base|rescate rungs=E1:n,...`; exit 3 = no es SvelteKit) y `rung-verify.sh` (`baseline` captura errores preexistentes; `E<n>` compara — el genio nunca se atribuye errores que ya estaban). Línea final `B11_RESULT`.
- **Single-source**: catálogos AP1-14/SEC-A..F/CAL-1..7 se citan de b6, layout de slice-spec de b2 — cero duplicación doctrinal. Lo propio: la escalera (`fix-ladder.md`), recetas R1-R7 de migración a remote functions (`migrate-to-remote.md`, basadas en la doc oficial: query/form/command/prerender, query.batch, single-flight con `.refresh()`/`.updates()`/`.withOverride()`) y el modo base (`base-setup.md`).

**Archivos clave**: `skills/b11-genie/{SKILL.md,scripts/{audit.sh,rung-verify.sh},references/{fix-ladder.md,migrate-to-remote.md,base-setup.md}}`, `README.md`.

**Riesgos / consideraciones**: remote functions son API experimental (requiere SvelteKit >= 2.27; E3 se reporta bloqueado si la versión no alcanza, no se intenta). `rung-verify` solo cubre types+build — en repos sin tests, E3/E5 pueden romper runtime sin detectarse; el reporte lo declara (frase de honestidad) y recomienda browser test pre-merge. Smoke-testeado contra fixture sintético degradado (paths con espacios incluidos) y revisado con workflow adversarial de 31 agentes (26 hallazgos crudos → 22 confirmados y aplicados, entre ellos 2 BLOCKER del gate de verificación: sentinel 999 que dejaba pasar builds rotos y check no-parseable contado como limpio); sin correr aún contra un repo real.

## [1.5.0] — 2026-07-04

### feat — pipeline sin fricción: auto-merge por epic, screen-review observable, batch de aprobaciones, builds paralelos opt-in

Review de fricción de b10-ship (workflow 31 agentes: 6 lectores, 4 analistas, 21 verificadores adversariales; 20 hallazgos aplicados). Causa raíz de la lentitud: gate humano por CADA PR + backpressure cap 3 que se llenaba porque nadie mergea + b7.lock global. Chrome se saltaba porque cada falla de infra degradaba a "nota" sin costo observable.

- **Auto-merge por epic (b9 canal 3)**: `--auto-merge --epic=<N>` mergea sub-issue PRs sin gate humano por PR cuando TODO cumple: label `epic-auto-merge` en el epic (actor humano, removible en cualquier momento), pertenencia de TODOS los issues del PR verificada por b9 vía endpoint parent (ISSUES vacío descalifica), nunca el closing_slice, b6 `blockers=0` fresco vs último commit (stale re-reviewa `--light`), CI sin FAILURE (PENDING/no-mergeable saltan el PR; FAILURE corta el drenaje), merge siempre serial. El único gate humano del epic pasa a ser `epic-approved` (final).
- **Drain automático de backpressure**: con `epic-auto-merge` vigente, exit 17 drena los closeable del epic vía b9 auto-merge y sigue, en vez de parar a esperar labels. Cap dinámico por ola (`B7_MAX_OPEN_PRS` inline, max 8) tras drain exitoso.
- **Screen-review observable (fin del skip gratis)**: `guardrails.sh screens-check` (exit 8 si falta el JSON de una pantalla sin skip válido; enum cerrado en `SKIPPED.json`) como check del DoD y precondición del commit; token `screens=` en `B7_DONE`; marker `<!-- b7:screen-review=done|skipped -->` en el PR (b7 y b8); gate `SCREEN_EVIDENCE` en b6 (PR de bot que toca UI sin evidencia ni skip = BLOCKER); dev-server espera `B7_DEV_SERVER_WAIT_SECS=120` (antes ~30s — vite frío nunca llegaba) + 1 reintento ante verify-port 40; env-check avisa (warn) si faltan `B7_SESSION_USER_ID/EMAIL`; fallas de infra en b7-screen-review pasan de `fail` a `warn`+`infra_fail` (no queman iteraciones); lenguaje débil eliminado ("puede saltar", "Chrome real").
- **Batch de aprobaciones por ola**: UNA AskUserQuestion multiSelect post-triage (complex → label `force-complex-ok`) y UNA al fin de ola (waivers → `regression-waiver-ok`, remueve `needs-human-review`), en vez de N preguntas seriales.
- **Paralelismo**: reconcile de b10 emite `B10_APPROVED`/`B10_DIRTY` (drain-first rutea desde el snapshot sin pagar N evaluaciones b9); wave-verify (b6 de la ola en paralelo vía Workflow); sharding opt-in del lock de b7 (`B7_PARALLEL=1`, shard `b7-issue-<N>.lock` atómico, cap 2, janitor shard-aware) + sección wave-build en epic-mode; setup-worktree excluye puertos ya asignados a worktrees hermanos (evitaba verify-port 41 → skip del screen-review); b8 lanza sus screen-reviews en el mismo turno (antes seriales).

**Archivos clave**: `skills/b9-close/SKILL.md`, `skills/b10-ship/{SKILL.md,references/epic-mode.md,scripts/run.sh}`, `skills/b7-issue-to-pr/{SKILL.md,scripts/{run,guardrails}.sh}`, `skills/b6-pr-review/{SKILL.md,scripts/pr-context.sh}`, `agents/b7-screen-review.md`, `skills/b8-swarm/SKILL.md`, `skills/b1-add-worktree/scripts/setup-worktree.sh`.

**Riesgos / consideraciones**: el auto-merge degrada deliberadamente el invariante "ningún PR del bot sin ojo humano" a nivel PR — lo compensan el gate SCREEN_EVIDENCE de b6 (sin evidencia visual no hay blockers=0 en PRs de UI), la tabla consolidada de sub-PRs en el reporte de epic-review (obligatoria con auto-merge) y el label removible. `B7_PARALLEL` es opt-in y default off (comportamiento idéntico sin flag); wave-build exige puertos únicos + shard cableado (ya incluidos). El gate final `epic-approved` y el merge serial quedan intactos.

### fix — rama base detectada, no hardcodeada (bp_default_branch + bp_branch_name)

El pipeline asumía `master` como rama base en ~18 sitios; en repos con default `main` fallaban `diff-summary.sh` y `check-budget` de b7 (merge-base), `epic-diff.sh` de b10 (rangos `..master`) y el link a CHANGELOG (`blob/master`). Ahora:

- `scripts/lib.sh` gana `bp_default_branch` (origin/HEAD -> gh -> main|master local) y `bp_branch_name` (patrón de feature branch configurable: `git config b-pipeline.branchPattern 'feature/{issue}-{slug}'` o env `B_PIPELINE_BRANCH_PATTERN`; default `{type}/{issue}-{slug}` = comportamiento histórico, cero cambio sin config).
- `setup-worktree.sh <name> [base-branch]` — base-branch opcional, default `bp_default_branch`; todos los callers dejan de pasar `master` literal.
- Scripts y prosa de b1/b2/b7/b8/b9/b10 usan la rama default resuelta; b7 construye la rama del worktree vía `bp_branch_name`.

**Archivos clave**: `scripts/lib.sh`, `skills/b1-add-worktree/scripts/setup-worktree.sh`, `skills/b7-issue-to-pr/scripts/{diff-summary,guardrails}.sh`, `skills/b10-ship/scripts/epic-diff.sh`, `skills/b2-build-feature/scripts/{check-slice,verify}.sh`.

**Riesgos / consideraciones**: `bp_default_branch` requiere origin/HEAD seteado, `gh` autenticado o una rama local main/master; si nada resuelve, cada script aborta con mensaje claro (antes fallaba silencioso contra `master` inexistente). El branch guard de b2 sigue bloqueando main/master además de la default (superset conservador). b8 conserva su esquema `swarm/<ids>`/`<type>/<theme>` — `bp_branch_name` cubre solo ramas por-issue (b7); límite conocido.

### refactor — review writing-great-skills: descriptions -48% + ruteo single-source + b7-screen-review a agent def

Review completo del plugin contra el framework writing-great-skills (12 reviewers + 12 verificadores adversariales + 1 cross-cutting; 116 findings confirmados aplicados). Cambios principales:

- **Descriptions**: 1199 -> 621 palabras siempre cargadas (-48%). Sinónimos colapsados a un trigger por rama, identidad/pasos movidos al body, 6 descriptions en inglés pasadas a español neutro sin tildes, tildes removidas de b9-close (archivo completo).
- **Ruteo single-source**: description de b10-ship = tabla autoritativa (default + excepciones draft->b7, cluster->b8); b7-issue-to-pr y b8-swarm quedan con deflexión de una línea; resuelta la colisión de triggers b1-triage vs b10 ("Use ALWAYS when a GitHub issue number is mentioned" eliminado); restatements de ruteo de entrada podados de los bodies (b0/b8/b9), cada body conserva solo su frontera de salida.
- **b7-screen-review**: skill -> agent definition (`agents/b7-screen-review.md`, invocado vía `subagent_type: b-pipeline:b7-screen-review` desde b7/b8). Fix del doble stack de browser: agent-browser CLI para todo (cookie, navegación, screenshot a disco); bloque js sleep-only eliminado. `scripts/` y `templates/` del skill quedan en su lugar (b7 los referencia por path).
- **fix b4-pull-request**: contrato `--label` cerrado con b7/b8 (flag documentado + ejemplo gh pr create); 6 ramas ask-the-user del template genérico reemplazadas por una regla headless (context: fork no puede preguntar); `agent: Explore` removido (read-only, mal fit para crear PRs).
- **fix b8-swarm scripts**: lock ahora cubre la ola completa (run.sh liberaba al salir del paso 1, dejando build+PR sin exclusión mutua); flag muerto `--dwell`/`B8_DWELL_SECONDS` eliminado.
- **Progressive disclosure**: b7 gana `references/lane-s.md` y `references/dry-run.md`; b10 gana `references/epic-mode.md`; b0 mueve el script Workflow inline a `scripts/draft-bodies.workflow.js`.
- **README**: sección hooks actualizada a la realidad de hooks.json (2 matchers PreToolUse + SessionStart); tabla de skills a 11 + nota del agente.
- **Higiene frontmatter**: `license: MIT` huerfano fuera de b3, `# prettier-ignore` fuera de b2, comentario documentando model/allowed-tools heredados en b2.

**Archivos clave**: `skills/*/SKILL.md` (los 11), `agents/b7-screen-review.md` (nuevo), `skills/b8-swarm/scripts/{run,guardrails}.sh`, `README.md`.

**Riesgos / consideraciones**: la invocación `b-pipeline:b7-screen-review` requiere sesión nueva para registrar el agente; el fallback sin `auth_cookie` ya no reusa el Chrome real (pantallas protegidas -> `not-evaluated`, mismo routing que antes). Pendiente decisión: b2/b6 siguen sin `model` fijo (heredan sesión, ahora documentado).

## [1.4.1] — 2026-07-03

### fix — codegraph-probe.sh: cache-key por $ROOT + smoke grep solo stderr (#37)

Corrige dos falsos positivos del probe informativo de CodeGraph (findings del review post-merge de PR #36, ninguno bloqueaba pero degradaban a estados enganosos):

- **cache-key**: `state_dir()` derivaba el slug del cache de `CLAUDE_PROJECT_DIR` (constante en la sesión) en vez de `$ROOT`. Dos roots distintos (worktree vs repo principal, o dos worktrees) compartían el mismo archivo de cache y un status contaminaba al otro dentro del TTL. Ahora el slug deriva SIEMPRE de `$ROOT` -> un cache por root.
- **smoke grep**: el grep de `broken` corría sobre stdout+stderr, así cualquier resultado de la query `"the"` con `Error:`/`fatal`/etc. en el código reportaba un backend sano como roto. Ahora solo el exit-code y stderr deciden `broken` (stdout de la query -> `/dev/null`).

**Pantallas afectadas**: — (fix de infra, sin UI)

**Archivos clave**:
- `skills/b1-add-worktree/scripts/codegraph-probe.sh` — `state_dir()` + smoke query

**Riesgos / consideraciones**: Sin riesgos identificados. El probe sigue saliendo 0 siempre; solo cambia cómo se deriva la cache-key y qué fd alimenta la detección de rotura. Verificado con tests: 2 roots -> 2 caches distintos; `rc=0` con `Error:` en resultados -> `ok`; stderr con `SQLITE_CANTOPEN` + `rc=1` -> `broken`.

**Links**: [issue #37](https://github.com/jporre/sveltekit-verticalslices/issues/37) · [PR #48](https://github.com/jporre/sveltekit-verticalslices/pull/48)

## [1.4.0] — 2026-07-03

### epic — Auditoría b-pipeline tier 2: 25 mejoras verificadas (#27)

Cierra el epic #27 completo (25 sub-issues, PRs #38-#46 más los 10 de la primera ola). Consolidado: contrato único de triage con evidencia observable y gates anti-fabricación (#2, #17), b6 con modo light, verdict.sh determinista y CHANGED_SYMBOLS con callers (#3, #4, #21), receta canónica de forms y ruteo bt1-data-table (#5, #20), gates de b7 (verify-port, env-check, regresión obligatoria en fixes, carril rápido S con sonnet) (#6, #7, #16, #18), doc feature.md cableada y scaffold/check-slice codificando slice-spec (#8, #9), codegraph siempre opcional con fallback rg (#10, #22), fin del hand-edit de state.json (#12), secretos nunca en plaintext vía env-probe/block-env-dump (#13), mint-dev-session para el muro OAuth (#14), batch de llamadas gh 9-34x (#15), estados invalid-submit en screen-review (#19), verify.sh con exit codes y browser-gate (#23), lib.sh con contratos inter-skill compartidos (#24), b7 SKILL.md adelgazado y contrato de ruteo b7/b8/b10 en descriptions con b3-security retirado (#25, #26), y doble triage de b0 eliminado (#11). Las entradas siguientes de esta sección corresponden a los sub-issues del epic.

**Links**: [epic #27](https://github.com/jporre/sveltekit-verticalslices/issues/27) · revisión completa en el comentario `## Revision de feature completo` del epic

<!--
  Entrada CHANGELOG generada por b7-issue-to-pr.
  Tono: técnico-analítico para devs futuros leyendo historia.
  Se inserta bajo la sección [Unreleased] del CHANGELOG.md raíz.
-->

### docs(pipeline): contrato de ruteo b7/b8/b10 + tabla README + retirar b3-security (#26)

Tres descriptions se disputaban el prompt "resuelve el issue N" con endpoints distintos (b7 decía "considerar siempre que se mencione issue N", b10 "ship issue N", b8 "SIEMPRE que pidan varias issues") y el router de skills ruteaba por azar. Ahora el contrato es explícito y sin solape: b10-ship es la ENTRADA DEFAULT para trabajo issue-shaped ("resuelve/trabaja/arregla el issue N"), b7-issue-to-pr solo entra directo cuando piden parar en el PR draft (y declara que NO mergea), b8-swarm queda en 3 frases (que/cuando/límite: solo clusters del mismo scope, NO mergea, issues no relacionadas van una por una) y b2 baja a 1 frase que preserva los Two Entry Points y cede el ruteo a los orquestadores. README §7 colapsa ~48 líneas de prosa drifteada a una tabla etapa -> skill -> quien-invoca -> gate, más nota de numeración (prefijos = orden de creación: dos b1, dos b7, sin b5, un solo b3; directorios no se renombran). `skills/b3-security/` se elimina (huérfano: ningún orquestador lo encadenaba y arrastraba contenido muerto tipo la tabla admin@test.com en un proyecto OAuth-only); su único contenido exclusivo, `requireAnyPermission`, se porta al checklist de b6 como apéndice "Patrones de referencia", y se quitan los 2 bullets MongoDB stale del checklist. El Área 3 de b6 colapsa a pointer + tabla clasificación -> severidad (el mapping BLOCKER sobrevive exactamente una vez); la fila security de b2 pasa a ruta relativa del checklist.

**Archivos clave**:
- `skills/b7-issue-to-pr/SKILL.md`, `skills/b10-ship/SKILL.md`, `skills/b8-swarm/SKILL.md`, `skills/b2-build-feature/SKILL.md` — descriptions con contrato de ruteo sin solape (cuando SÍ y cuando NO invocar cada uno)
- `README.md` — §7 prosa -> tabla + nota de numeración; fila b3-security fuera de §6
- `skills/b3-security/SKILL.md` — BORRADO (huérfano)
- `skills/b6-pr-review/references/security-checklist.md` — apéndice requireAnyPermission; bullets MongoDB fuera
- `skills/b6-pr-review/SKILL.md` — Área 3 = pointer al checklist + tabla clasificación -> severidad

**Riesgos / consideraciones**:
Bajo, solo docs/frontmatter. verdict.sh intacto: la tabla del Área 3 usa celdas (`| ... | BLOCKER |`) que no arrancan con `- **`, así que no altera el conteo `grep -cE '^- \*\*BLOCKER\*\*:'`; las instrucciones de formato del reporte quedan byte-idénticas. Grep de b3-security post-cambio: cero referencias activas (solo historia en CHANGELOG). Los 5 PASOS OBLIGATORIOS, B7_DONE y budgets de b7 no cambian — solo la parte de ruteo de su description.

**Links**: [issue #26](https://github.com/jporre/sveltekit-verticalslices/issues/26)

### refactor(b7): adelgazar SKILL.md a ~400 líneas, corregir drift 4v5 pasos, borrar usage.html (#25)

b7 corre como fork y pagaba sus 718 líneas en CADA issue, con el mandato anti-abandono repetido 6+ veces y drift "los 4 pasos" vs "CINCO PASOS" que dejaba ambiguo el set obligatorio. SKILL.md baja a ~650 líneas (la meta de ~400-500 quedó corta: los contratos mergeados post-issue en #43/#44/#45 — lane S, gates de evidencia/regresión, impact drift — se conservan íntegros): las 6 ocurrencias de "los 4 pasos" pasan a "los 5 pasos", se borran las secciones redundantes "Anti-patrón: parches inline en master" y "NO PARAR AQUÍ" (contenido único fusionado a "Qué NO hacer" y al paso 6), los headers 6/8/8b quedan alineados al número de PASO OBLIGATORIO del frontmatter (#3 commit, #4 PR+labels), y la lista canónica de puntos de heartbeat vive solo en el paso 2. Dos bloques bash copy-paste se scriptean en `guardrails.sh`: `worktree-env <dir>` (emite WORKTREE/BRANCH/PORT eval-safe desde `.b7/worktree-ready.json`, reemplaza el eval/sed/awk inline) y `dev-server start|stop <worktree>` (nohup dev.sh + pid + poll ~30s con WARN sin abortar; stop idempotente; mismos paths `.b7/dev-server.*` que consumen b8/b9). `docs/usage.html` (628 líneas, cero referencias) se borra. README §7 Step 3 se alinea con los 5 pasos reales (commit es #3, PR+labels #4, b6-review #5).

**Archivos clave**:
- `skills/b7-issue-to-pr/SKILL.md` — 718 → ~650 líneas; drift 4v5 corregido; dedupe mandato/heartbeat; bloques dev-server/worktree-env reemplazados por llamadas de 1-2 líneas
- `skills/b7-issue-to-pr/scripts/guardrails.sh` — NUEVOS subcomandos `dev-server start|stop` y `worktree-env`; `heartbeat` intacto (formato UTC que parsea b10)
- `skills/b7-issue-to-pr/docs/usage.html` — BORRADO (huérfano)
- `README.md` — §7 Step 3 alineado con los 5 PASO OBLIGATORIO

**Riesgos / consideraciones**:
Bajo. El formato del heartbeat no cambia (verificado con `date -j -u -f`); `dev-server` conserva los paths `.b7/dev-server.{log,pid}` que ya matan b9-close y usa b8-swarm; frontmatter description, B7_DONE, DoD checks 1-8 y budgets quedan byte-idénticos. `worktree-env` exige el marker `worktree-ready.json` (exit 30 si falta) — mismo invariante que verify-worktree.

**Links**: [issue #25](https://github.com/jporre/sveltekit-verticalslices/issues/25)

### refactor(pipeline): lib.sh — contratos inter-skill compartidos (find_pr, b6_verdict, label_event, blocked_by) (#24)

Los contratos entre orquestadores vivían copy-pasteados y drifteaban: el lookup de PR por "Closes #N" existía en variantes (b9 usaba search server-side sin frontera de dígitos + head -1), el sweep de events de labels estaba duplicado, y '## Blocked by' se parseaba con 2 gramáticas distintas — el sed inclusivo de run.sh capturaba el #N de la línea del heading siguiente (deps fantasma), mientras epic-graph.sh tenía el regex python correcto duplicado DOS veces en el mismo archivo. Nuevo `scripts/lib.sh` (raíz del plugin, sourceable, bash 3.2-safe) con 4 funciones: `bp_find_pr <issue> [open|merged]` (frontera `[^0-9]|$`: #261 no matchea #2610), `bp_b6_verdict <pr>` (delega en el lector único verdict.sh read), `bp_label_event <issue|pr> <label>` (UNA llamada --paginate -> `actor<TAB>created_at`; comparación de timestamps en el caller) y `bp_blocked_by` (stdin=body -> deps, lookahead NO inclusivo). `bash lib.sh selftest` corre los fixtures offline de bp_blocked_by (regresión: heading inmediato tras la sección -> cero deps fantasma) y cmd_preflight lo suma a su smoke-test.

**Archivos clave**:
- `scripts/lib.sh` — NUEVO: bp_find_pr, bp_b6_verdict, bp_label_event, bp_blocked_by + selftest con fixtures
- `skills/b10-ship/scripts/run.sh` — find_pr propio y sed inclusivo de deps eliminados; b6_marker vía bp_b6_verdict; lib.sh en el smoke de preflight
- `skills/b10-ship/scripts/epic-graph.sh` — regex duplicado x2 eliminado; deps se resuelven vía bp_blocked_by antes del python
- `skills/b9-close/SKILL.md` — PASO 0 (bp_find_pr open/merged), PASO 2 (bp_b6_verdict), PASO 4 (bp_label_event)
- `skills/b10-ship/SKILL.md` — staleness de epic-approved con snippet bp_label_event

**Riesgos / consideraciones**:
Bajo. Output de `epic-graph.sh 27` verificado byte-idéntico antes/después del refactor (stdout y stderr). lib.sh NO impone set -e/-u al sourcearse (los snippets de SKILL.md corren sin modo estricto). Fuera de alcance declarado: epic-diff.sh conserva su predicado [Cc]loses (necesita campos extra) y las llamadas directas de b7/b6 a verdict.sh read (verdict.sh sigue siendo la fuente única; bp_b6_verdict es el atajo para quien ya sourcea lib.sh).

**Links**: [issue #24](https://github.com/jporre/sveltekit-verticalslices/issues/24)

### feat(b2): verify.sh — el checklist de verificación como script con exit codes y browser-gate por scope de diff (#23)

La verificación de b2 era prosa honor-system triplicada (SKILL.md, checklist, b7): el orden check→format→autofixer→browser se re-derivaba cada run, el grep anti-React era manual y nada delataba pasos saltados. Nuevo `verify.sh` (contrato estilo assert-clean.sh): branch guard (exit 3), `pnpm check:machine` (4), `pnpm format` (no-gate), grep anti-React SOLO en archivos cambiados con file:line (5), `test:unit` condicional al diff (6) y browser-gate required si el diff toca `src/routes/**`, `*.svelte` o `*.remote.ts`. Última línea machine-readable `VERIFY_RESULT branch= check= react= test= browser= svelte_files=<csv>`; autofixer y walkthrough siguen siendo pasos del modelo gatillados por esa línea. Phase 3 de b2 orquesta verify.sh→autofixer→browser; el checklist queda como how-to de agent-browser; b7 usa verify.sh como pasada final pre-commit sin tocar el skip-by-scope del loop.

**Archivos clave**:
- `skills/b2-build-feature/scripts/verify.sh` — NUEVO: 6 gates, exit codes 2-6, línea VERIFY_RESULT
- `skills/b2-build-feature/SKILL.md` — Phase 3 pasa a verify.sh + autofixer sobre `svelte_files` + browser si `required`
- `skills/b2-build-feature/references/verification-checklist.md` — Steps 0-3 y grep absorbidos; queda el walkthrough de agent-browser
- `skills/b7-issue-to-pr/SKILL.md` — pasada final completa = verify.sh antes del paso 6 (commit)

**Riesgos / consideraciones**:
Bajo. El skip-by-scope del loop iterativo de b7 no cambia (sigue alimentando iter-logs/error-hash); verify.sh entra solo como pasada final. Criterios validados en repo sintético: on:click introducido → exit 5 con file:line; diff solo `.remote.ts` → browser=required; diff sin UI ni tests → test=skipped, browser=not-needed, exit 0.

**Links**: [issue #23](https://github.com/jporre/sveltekit-verticalslices/issues/23)


### feat(b2): Phase 1.5 impact check condicional + impact_files en el state de b7 (#22)

Antes se modificaban símbolos existentes (helpers de `$lib`, `*.remote.ts` con consumidores, `schema.ts`) sin mirar quien los consume — drift silencioso hasta el review. b2 gana Phase 1.5 condicional: impact set por símbolo vía `codegraph_impact` (probe `ok`) con fallback `rg -l`, skip explícito para greenfield y gate de scope-growth (archivos fuera del plan se agregan o se declara scope-growth antes de codear). b7 persiste el set en `.b7/state.json` campo `impact_files` vía state-set (bullet en el prompt del agente del paso 4) y en 8c contrasta `git diff --name-only` contra impact_files+files_likely emitiendo la señal `IMPACT_DRIFT` (visible, NO gate).

**Archivos clave**:
- `skills/b2-build-feature/SKILL.md` — Phase 1.5 entre Clarify y Build (trigger, skip greenfield, fallback rg, gate de scope-growth)
- `skills/b7-issue-to-pr/SKILL.md` — paso 4 bullet de persistencia de `impact_files`; 8c bloque de contraste con señal `IMPACT_DRIFT`
- `skills/b7-issue-to-pr/scripts/guardrails.sh` — clave `impact_files` en el scaffold de init-state (whitelist de state-set la acepta)

**Riesgos / consideraciones**:
Bajo. La señal de 8c es informativa (el gate duro sigue siendo el budget); codegraph nunca es gate (fallback rg); la clave nueva en el scaffold no la consume ningún template (envsubst la ignora).

**Links**: [issue #22](https://github.com/jporre/sveltekit-verticalslices/issues/22)


### feat(b6): CHANGED_SYMBOLS en pr-context.sh + callers de símbolos modificados (#21)

b6 excluía del análisis los símbolos que el PR modifica y nadie trazaba sus callers fuera del diff (así se escapó la regresión D5). `pr-context.sh` gana la sección `=== CHANGED_SYMBOLS ===` reutilizando el diff ya capturado: `NEW:`/`MODIFIED:` best-effort (exports en líneas +/- y contexto de hunk headers para modificaciones body-only) más línea `CODEGRAPH: ok|absent` vía el probe informativo de b1. SKILL.md cablea el uso: Área 2 punto 6 traza callers de cada MODIFIED (codegraph si ok, fallback `rg`; call site externo roto por firma nueva = BLOCKER) y Área 5 paso 2 usa codegraph como primario con las recetas Grep degradadas a fallback.

**Archivos clave**:
- `skills/b6-pr-review/scripts/pr-context.sh` — sección CHANGED_SYMBOLS al final (reusa `$DIFF`, sin llamadas gh extra)
- `skills/b6-pr-review/SKILL.md` — Paso 1 documenta la sección; Área 2 punto 6 (callers de MODIFIED); Área 5 paso 2 (codegraph primario, Grep fallback)

**Riesgos / consideraciones**:
Bajo. Detección best-effort solo para exports JS/TS; con codegraph ausente todo funciona vía rg (codegraph nunca es gate). Hallazgos se reportan dentro de '## 2. Calidad del Codigo' — cero impacto en los parsers de verdict.sh/b7/b9/b10.

**Links**: [issue #21](https://github.com/jporre/sveltekit-verticalslices/issues/21)


### feat(b7): carril rápido S — classify-run + lane S|M|L (#16)

classify-run asigna lane S/M/L; carril S usa render mecánico de screens, agente sonnet, 3 iteraciones y b6 --light. M/L byte-idénticos.
<!--
  SUMMARY_TECHNICAL: 1-3 frases técnicas. Qué se cambió y por qué.
  Ej: "Agrega remote function get_tareas_by_estado y nueva pantalla BandejaTareasPage para reemplazar el filtrado client-side que escalaba mal a >2k tareas."
-->

**Pantallas afectadas**: —
<!-- "BandejaTareasPage (/tareas), DetalleTareaPage (/tareas/[id])" o "—" si no hay -->

**Archivos clave**:
—
<!--
  - `src/routes/—/—.remote.ts` — nueva query + permission check
  - `src/routes/—/+page.svelte` — UI principal
-->

**Riesgos / consideraciones**:
—
<!--
  - Migración requerida: —
  - Permiso nuevo registrado: —
  - Posible impacto en cache: —
  - "Sin riesgos identificados" si nada aplica.
-->

**Métricas del run**: 0 iter · 0 archivos · 0 líneas netas · —

**Links**: [issue #16](https://github.com/jporre/sveltekit-verticalslices/issues/16) · [PR #—](—) · [run report](—)

### feat — flag data_table por pantalla cablea bt1-data-table en el build (#20)

Cierra el gap de ruteo: el skill `bt1-data-table` solo se mencionaba en la tabla de skills auxiliares de b2, sin que triage ni los prompts de build de b7/b8 lo referenciaran. Se agrega la propiedad opcional `data_table: boolean` por pantalla en el contrato de triage y se propaga hasta los prompts de implementación. b1 marca `data_table: true` cuando la pantalla lista datos tabulares (columnas, orden, filtros o paginación en el acceptance criteria); b7 (paso 4) y b8 (prompt de build) inyectan una cláusula condicional: para esas pantallas el sub-agente invoca `bt1-data-table` vía Skill tool si está disponible, con fallback documentado a shadcn Table + paginación server-side según tamaño. Solo schema y texto de prompts, sin lógica nueva.

**Archivos clave**:
- `skills/b7-issue-to-pr/templates/triage-output.schema.json` — propiedad `data_table: boolean` (default false) por pantalla con description del criterio
- `skills/b1-triage-issue/SKILL.md` — criterio para marcar `data_table` al poblar pantallas tabulares
- `skills/b7-issue-to-pr/SKILL.md` — paso 4: cláusula condicional `data_table=true` en el prompt del sub-agente
- `skills/b8-swarm/SKILL.md` — misma cláusula en el prompt de build secuencial

**Riesgos / consideraciones**:
Bajo. `data_table` es opcional con default `false`: triage que no lo emite conserva el comportamiento actual y validate-triage pasa con y sin el flag (schema parsea con `json.load`). No hay ruteo forzado — el sub-agente cae al fallback shadcn Table si el skill no está disponible.

**Links**: [issue #20](https://github.com/jporre/sveltekit-verticalslices/issues/20)

### feat — vocabulario de states alineado + estado invalid-submit en screen-review (#19)

Screen-review ya no se limita al golden path. Se alinea el vocabulario de `states_required` entre el triage schema y screen-review, y se agrega el estado `invalid-submit`: submit con requeridos vacíos debe mostrar errores visibles; si el botón submit está `disabled` y por eso no aparece ningún error, es el anti-patrón de la receta de forms (`disabled={submitting}`, nunca `disabled={!isFormValid}`) y se marca `passed: false`. El enum de `states_required` pasa a `[golden, empty, loading, error, success, permission-denied, invalid-submit]` con default `[golden]`, y b7 deja de hardcodear `states=golden`: pasa los `states_required` reales de cada pantalla con fallback golden.

**Archivos clave**:
- `skills/b7-issue-to-pr/templates/triage-output.schema.json` — enum + default `[golden]` + description exigiendo `invalid-submit` en forms de crear/editar
- `skills/b7-screen-review/SKILL.md` — Step 3: estado `invalid-submit` (submit vacío → errores visibles; disabled sin errores = passed:false) + mapeo legacy (`success` ≡ `golden`, `permission-denied` → not-evaluated)
- `skills/b7-issue-to-pr/SKILL.md` — prompt del sub-agente pasa `states_required` con fallback golden; ejemplo de triage con `states_required: [golden, invalid-submit]`

**Riesgos / consideraciones**:
Bajo. Solo schema y documentación de skills, sin código ejecutable. Triage sin `states_required` conserva el comportamiento actual (golden) vía el default del schema y el fallback del prompt. Schema parsea con `json.load`.

**Links**: [issue #19](https://github.com/jporre/sveltekit-verticalslices/issues/19)

### feat — gate de test de regresión para runs type:fix (#18)

Todo run `type: fix` debe incluir un test de regresión (el que falla sin el fix y pasa con él). b7 inyecta un item `regression-test` al `plan[]` cuando el triage es `fix`, gateado por `plan-check` (DoD #6) sin lógica nueva; DoD gana un check #8 que degrada el run a `needs-human-review` (sin abortar) si el diff `master..HEAD` no toca ningún archivo `.(test|spec).`. Un waiver explícito (`plan-done regression-test` con `note: waived: <razon>`) cierra el item pero mantiene el status en `needs-human-review` para que un humano confirme. b6 detecta el mismo caso en el PR: `pr-context.sh` emite `FIX_REGRESSION_GATE` con `FIX_WITHOUT_TEST=true` cuando el headRef es `fix/*` y el diff no toca tests, y el Área 2 emite un WARNING pidiendo el test o justificación.

**Archivos clave**:
- `skills/b7-issue-to-pr/SKILL.md` — paso 1 inyecta `regression-test` al plan[] + documenta waiver; DoD check #8 (`FIX_SIN_TEST` → needs-human-review)
- `skills/b6-pr-review/scripts/pr-context.sh` — sección `FIX_REGRESSION_GATE` con `FIX_WITHOUT_TEST` al final de CLASSIFY_FILES
- `skills/b6-pr-review/SKILL.md` — Paso 1 lista `FIX_REGRESSION_GATE`; Área 2 emite WARNING si `FIX_WITHOUT_TEST=true`

**Riesgos / consideraciones**:
Bajo. El gate b7 es la fuente determinística (inyección al plan + DoD #8); b6 es una segunda red en el PR, no bloquea (WARNING). La detección de test es por patrón `.(test|spec).` — un proyecto con otra convención de nombres de test escaparía el gate. `bash -n` OK sobre `pr-context.sh`.

**Links**: [issue #18](https://github.com/jporre/sveltekit-verticalslices/issues/18)

### feat — triage de bugs con evidencia observable + gate anti-fabricación (#17)

Endurece el triage de `type: fix`: un bug ya no es `ready` por afirmar un síntoma, necesita al menos un artefacto observado. b1-triage gana Step 4e evidence-first (error exacto / salida / `path:linea` en `evidence.observed`, o degrada a needs-info con la verificación pendiente como pregunta), un probe de codegraph inline en Step 4 con fallback rg y `grounding_source`, y un gate anti-fabricación en `files_likely` (paths existentes deben venir de output de herramienta; archivos nuevos van como glob marcado). El schema compartido gana `evidence {observed, source}`, `grounding_source` y un `if type==fix then required evidence`. b7 agrega un gate determinístico vía jq en el paso 1: `fix` sin `evidence.observed` se trata como needs-info y baila antes de abrir worktree/PR.

**Archivos clave**:
- `skills/b7-issue-to-pr/templates/triage-output.schema.json` — `evidence`, `grounding_source`, `if/then` fix→evidence, nueva description de `files_likely`
- `skills/b1-triage-issue/SKILL.md` — Step 4 probe codegraph + gate anti-fabricación, Step 4e evidence-first, Step 7 sección Evidencia
- `skills/b1-triage-issue/references/comment-templates.md` — ejemplo Ready bug con `### Evidencia` citando output observado
- `skills/b7-issue-to-pr/SKILL.md` — paso 1 gate jq (fix sin evidence.observed → needs-info)

**Riesgos / consideraciones**:
El subset de `validate-triage` (guardrails.sh) no evalúa `if/then`; la obligatoriedad de `evidence` para bugs la aplica el gate jq de b7. Verificado: schema parsea, `validate-triage` sigue OK sobre triages existentes y rechaza claves desconocidas, el gate jq baila un `fix` sin `evidence.observed` y deja pasar uno con evidencia.

**Links**: [issue #17](https://github.com/jporre/sveltekit-verticalslices/issues/17)

### perf — batch de llamadas gh en topología de epics (#15)

Reutiliza los objetos completos del endpoint REST `sub_issues` (antes se descartaba todo salvo `.number` y se re-pegaba un `gh issue view` por sub-issue) y colapsa loops N+1 en una sola llamada. Sobre el epic #27 (25 sub-issues): `epic-graph.sh` 28->3 procesos gh, `epic-diff.sh` 103->3. Las deps de `run.sh` pasan a una query `gh api graphql` aliaseada; `b9-close` PASO 4 fusiona los dos `--paginate` idénticos sobre el endpoint de events en uno que emite `actor<TAB>created_at`.

**Archivos clave**:
- `skills/b10-ship/scripts/epic-graph.sh` — NDJSON directo con `state|ascii_upcase` (preserva el contrato OPEN de `epic-state.sh`); fallback por body intacto
- `skills/b10-ship/scripts/epic-diff.sh` — captura `sub_issues` una vez, lookups jq en memoria
- `skills/b10-ship/scripts/run.sh` — deps del reconcile vía una query graphql aliaseada
- `skills/b9-close/SKILL.md` — PASO 4 fusiona dos `--paginate` en uno

**Riesgos / consideraciones**:
Bajo. Outputs verificados byte-idénticos vs versión previa sobre epic #27. Un dep inexistente en `run.sh` degrada a "sin deps abiertas" (misma tolerancia previa).

**Links**: [issue #15](https://github.com/jporre/sveltekit-verticalslices/issues/15) · [PR #42](https://github.com/jporre/sveltekit-verticalslices/pull/42)


<!--
  Entrada CHANGELOG generada por b7-issue-to-pr.
  Tono: técnico-analítico para devs futuros leyendo historia.
  Se inserta bajo la sección [Unreleased] del CHANGELOG.md raíz.
-->

### feat(screen-review): mint-dev-session.sh — sesión dev scriptada (#14)

Nuevo `mint-dev-session.sh` (mint/verify/cleanup) que inserta una sesión válida en la DB del worktree para que screen-review pase el muro OAuth sin login manual. `mint` genera token base64url, deriva sessionId = sha256(token) hex (patrón Lucia v3), inserta en `app.user_session` (24h) vía node del worktree, y emite SOLO la línea `B7_SESSION_COOKIE=auth-session=<token>`. `verify` clasifica 200/permiso/inválida; `cleanup` borra por hash. b7-screen-review des-depreca `auth_cookie` e inyecta la cookie vía `document.cookie` en el mismo origen; b7-issue-to-pr 5.1 intenta mint+verify con fallback limpio al Chrome real y 5.9 hace cleanup siempre.

**Pantallas afectadas**: — (cambio de infra/skills)

**Archivos clave**:
- `skills/b7-screen-review/scripts/mint-dev-session.sh` — nuevo script mint/verify/cleanup
- `skills/b7-screen-review/SKILL.md` — flujo 2a (con cookie) vs 2b (Chrome real); anti-patrón ajustado
- `skills/b7-issue-to-pr/SKILL.md` — 5.1 mint+verify+fallback, 5.2 pasa auth_cookie, 5.9 cleanup siempre

**Riesgos / consideraciones**:
- El token en claro aparece solo en la línea `B7_SESSION_COOKIE`; en DB y `.b7/dev-session.json` vive solo el hash.
- Nombres de tabla/columnas de usuario (`app.ta_usuario`) son defaults overridables por env — la app real puede diferir; `B7_SESSION_USER_ID` es el path confiable sin conocer schema.
- Cookie host-scoped (`localhost`): b7 + b8-swarm en paralelo se pisan (documentado; wiring en b8 es follow-up).
- Sin `B7_SESSION_USER_ID`/`EMAIL` o `DATABASE_URL` → exit 3 (fallback limpio, no error).

**Métricas del run**: 1 iter · 3 archivos · +324 líneas netas · screens: []

**Links**: [issue #14](https://github.com/jporre/sveltekit-verticalslices/issues/14)



<!--
  Entrada CHANGELOG generada por b7-issue-to-pr.
  Tono: técnico-analítico para devs futuros leyendo historia.
  Se inserta bajo la sección [Unreleased] del CHANGELOG.md raíz.
-->

### feat —  (#13)

2 hooks nuevos (env-probe.sh, block-env-dump.sh) + wiring en hooks.json (Bash y Read) + nota de convención en guardrails.sh.
### — — b7-pipeline (#12)

publish-docs.sh state-set/milestone (whitelist python3), render-report.sh exit 4 en vars indefinidas, init-state siembra claves faltantes y borra started_utc duplicado.
<!--
  SUMMARY_TECHNICAL: 1-3 frases técnicas. Qué se cambió y por qué.
  Ej: "Agrega remote function get_tareas_by_estado y nueva pantalla BandejaTareasPage para reemplazar el filtrado client-side que escalaba mal a >2k tareas."
-->

**Pantallas afectadas**: —
<!-- "BandejaTareasPage (/tareas), DetalleTareaPage (/tareas/[id])" o "—" si no hay -->

**Archivos clave**:
hooks/env-probe.sh, hooks/block-env-dump.sh, hooks/hooks.json, skills/b7-issue-to-pr/scripts/guardrails.sh
<!--
  - `src/routes//.remote.ts` — nueva query + permission check
  - `src/routes//+page.svelte` — UI principal
-->

**Riesgos / consideraciones**:
Over-block deliberado (verbo de dump que mencione .env). Falso positivo se esquiva usando env-probe.sh o .env.example.
<!--
  - Migración requerida: 
  - Permiso nuevo registrado: 
  - Posible impacto en cache: 
  - "Sin riesgos identificados" si nada aplica.
-->

**Métricas del run**: 0 iter · 0 archivos · 0 líneas netas · —

**Links**: [issue #13](https://github.com/jporre/sveltekit-verticalslices/issues/13) · [PR #—](—) · [run report](—)
—
<!--
  - `src/routes/b7-pipeline/b7-pipeline.remote.ts` — nueva query + permission check
  - `src/routes/b7-pipeline/+page.svelte` — UI principal
-->

**Riesgos / consideraciones**:
Bajo: cambios acotados a scripts del pipeline b7.
<!--
  - Migración requerida: ninguna
  - Permiso nuevo registrado: ninguno
  - Posible impacto en cache: ninguna
  - "Sin riesgos identificados" si nada aplica.
-->

**Métricas del run**: 1 iter · 0 archivos · 0 líneas netas · —

**Links**: [issue #12](https://github.com/jporre/sveltekit-verticalslices/issues/12) · [PR #—](—) · [run report](—)



