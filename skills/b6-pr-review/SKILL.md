---
name: b6-pr-review
description: 'Review de un PR de GitHub (calidad, seguridad, anti-patrones SvelteKit) con veredicto publicado. "Revisar PR N" pedido por un humano = terminar: sincroniza, revisa y con 0 blockers encadena b9-close (merge + limpieza). Lo encadenan b7/b9/b10 (--auto, --light).'
context: fork
effort: low
---

## User Input

```text
$ARGUMENTS
```

> Skill `context: fork`: el subagente solo ve el cuerpo de este `SKILL.md`. El placeholder `$ARGUMENTS` de arriba es la ÚNICA vía por la que el número/URL de PR y los flags (`--auto`, `--light`) llegan al fork — el harness lo sustituye. Si aparece vacío o sin sustituir, derivar el PR de la branch actual (Paso 0).
>
> **Por qué fork:** el diff completo, los archivos leídos enteros y el contexto de `pr-context.sh` son 10-40 KB que, sin fork, se quedan en el contexto de la sesión y se re-leen en cada request hasta el final. El fork los quema al terminar y devuelve solo el handoff del Paso 5. El contrato con los orquestadores no cambia: viaja por el marker `<!-- b6:verdict -->` en el PR y la línea `B6_VERDICT`, no por el contexto.

**Pedir la revisión es pedir terminar.** Sin `--auto` lo pidió un humano: el PR está listo para cerrarse. Lo obvio se hace, no se pregunta ni se reporta — lo que falta commitear se commitea y se pushea (Paso 0), la descripción mala se reescribe (Área 1), el reporte se publica, y con 0 blockers el handoff ordena el cierre (`NEXT` del Paso 5). Este skill nunca usa `AskUserQuestion`.

**Flag `--auto`** (lo pasan los orquestadores b7/b9/b10): el orquestador ya sincronizó el worktree y decide qué sigue — saltar el sync del Paso 0 y no emitir `NEXT`. Todo lo demás es idéntico.

**Flag `--light`** (revisión acotada para PRs chicos): reduce la profundidad de lectura sin cambiar el reporte ni el veredicto. **Modo efectivo = flag O size-gate**: el `pr-context.sh` emite la sección `=== REVIEW_MODE ===` con `light` o `full` según su size-gate (los umbrales viven en el script); si se pasa `--light`, se fuerza `light` aunque el gate diga `full`. Las reglas por área del modo `light` están en los callouts `> Modo light:` de las Áreas 2–5.

El reporte, el marker `<!-- b6:verdict -->` y la línea `B6_VERDICT` son **idénticos en ambos modos** (los parsers de b7/b9/b10 no cambian); en `light` la cabecera del reporte agrega `modo: light`.

**Presupuesto.** Una sola pasada: sin `Workflow`, sin agentes paralelos ni verificadores "skeptic" (el review multi-agente de una corrida real costó US$ 18 de US$ 30). Tope de 20 tool uses por review (`pr-context.sh` cuenta como uno); si el PR no cabe, publicar `modo: light` con lo cubierto en vez de seguir leyendo. Solo un hallazgo `BLOCKER`/`WARNING` merece una segunda lectura puntual del archivo antes de publicarlo; `SUGGESTION` sale sin reverificar.


# SvelteKit PR Review

> **Multi-harness:** en pi, los mecanismos de Claude Code se mapean a equivalentes (`AskUserQuestion`→pregunta en texto, `Agent(subagent_type=…)`→tool `subagent`, `Skill(bN-…)`→`read` del SKILL.md de ese skill, `Workflow`→tool `subagent` con `workflowScript`, `PushNotification`→omitir). Tabla completa: README § *Instalación alternativa: pi*. En Claude Code todo funciona como está escrito.

Revisa un pull request existente en GitHub con foco en calidad, seguridad, y patrones correctos de SvelteKit/Svelte 5.

**Regla crítica**: Ejecuta herramientas PRIMERO, analiza DESPUÉS. Cada paso empieza con un tool call.

## Paso 0: Identificar el PR

Determina el número del PR desde los argumentos del usuario. Si proporcionaron una URL, extrae el número. Si no proporcionaron número, busca el PR del branch actual:

```bash
gh pr view --json number --jq '.number' 2>/dev/null
```

Si no hay PR, informa al usuario que necesitas un PR existente.

**Sin `--auto` — sincronizar antes de revisar.** El review tiene que cubrir TODO el trabajo; revisar con cambios sueltos obliga a re-revisar después.

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root" 2>/dev/null || ls -d "$HOME"/.claude/plugins/marketplaces/b-pipeline* 2>/dev/null | head -1)"
BRANCH=$(gh pr view <PR_NUMBER> --json headRefName --jq .headRefName)
WT=$(git worktree list --porcelain | awk -v b="refs/heads/$BRANCH" '/^worktree /{wt=$2} $0=="branch "b{print wt}')
[ -n "$WT" ] && { bash "$PLUGIN_ROOT/skills/b1-add-worktree/scripts/assert-clean.sh" "$WT" --fix; echo "ASSERT_EXIT=$?"; }
```

- `ASSERT_EXIT=6` (código sin commitear) → `Skill b-pipeline:b3-git-commit` desde `$WT`; seguir solo con su línea `B3_DONE`.
- Con `$WT`: `git -C "$WT" push origin "$BRANCH"` siempre (idempotente).
- Sin `$WT` (la branch no está en ningún checkout local): nada que sincronizar.

## Paso 1: Recolectar contexto (ejecutar INMEDIATAMENTE)

Ejecuta el script que recopila todo el contexto del PR:

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root" 2>/dev/null || ls -d "$HOME"/.claude/plugins/marketplaces/b-pipeline* 2>/dev/null | head -1)"
# Agregar `--light` como segundo arg si el usuario/orquestador pasó ese flag (fuerza modo light).
bash "$PLUGIN_ROOT/skills/b6-pr-review/scripts/pr-context.sh" <PR_NUMBER> [--light]
```

Lee el output completo. El script entrega:

- **REVIEW_MODE**: `light` o `full` (size-gate + flag). Determina la profundidad de las Áreas 2–5 (ver flag `--light` arriba).
- **PR_META**: título, descripción, autor, stats
- **PR_FILES**: archivos cambiados
- **PR_DIFF_STAT**: diffstat per-archivo (solo en modo `full`)
- **PR_DIFF**: el diff completo
- **PR_COMMITS**: historial de commits
- **PR_CHECKS**: `HEAD_SHA=` del último commit, la línea `LOCAL_CI=...` y la línea `BROWSER_CHECK=...` del cuerpo del PR, y `TOCA_UI=... BROWSER_OK=...`. Alimenta el punto 6 del Área 1.
- **CLASSIFY_FILES**: archivos clasificados por tipo (LOAD_SERVER, REMOTE_FUNCTION, API_ENDPOINT, SVELTE_COMPONENT, etc.)
- **GATE_FINDINGS**: líneas `- **SEVERIDAD**:` ya formateadas de los gates mecánicos (fix sin test; pantalla sin prueba de navegador en verde; reglas de tabla, con su línea `TABLE_RULES=`) — se copian tal cual.
- **FIX_REGRESSION_GATE**: `FIX_WITHOUT_TEST=true|false` — true cuando el PR es `fix/*` y el diff no toca ningún archivo `.(test|spec|e2e).` (gate de regresión; ver Área 2)
- **CHANGED_SYMBOLS**: símbolos exportados del diff (líneas `NEW:` / `MODIFIED:` / `REMOVED:`, best-effort). Alimenta el punto 6 del Área 2 y el paso 2 del Área 5.

## Paso 2: Leer CLAUDE.md del proyecto

Lee el CLAUDE.md del proyecto para entender las convenciones específicas:

```bash
cat CLAUDE.md
```

Esto te da la arquitectura feature-first, convenciones de código, y patrones esperados.

## Paso 3: Revisar en 5 áreas

Analiza el diff y los archivos cambiados en las cinco áreas de revisión. Para cada área, indica hallazgos con severidad:

- **BLOCKER**: Debe corregirse antes de merge. Problemas de seguridad, bugs claros, violaciones de arquitectura graves.
- **WARNING**: Debería corregirse. Malas prácticas, anti-patrones, deuda técnica significativa.
- **SUGGESTION**: Mejora opcional. Estilo, simplificación, oportunidades de refactor.
- **OK**: El área está bien. Confirma brevemente por qué.

**Formato de finding — OBLIGATORIO (una línea, al principio de línea):** cada
BLOCKER, WARNING y SUGGESTION se escribe como una línea que arranca con `- **SEVERIDAD**:`

```
- **BLOCKER**: <archivo:linea> <descripcion en una linea>
- **WARNING**: <archivo:linea> <descripcion en una linea>
- **SUGGESTION**: <archivo:linea> <descripcion en una linea>
```

`verdict.sh` **computa el veredicto contando estas líneas** (`grep -cE '^- \*\*BLOCKER\*\*:'`),
no interpreta prosa. Por eso: un hallazgo por línea, sin la severidad suelta en
medio de un párrafo, y la tabla resumen usa celdas (`| Código | BLOCKER |`) que NO
empiezan con `- **` — así no se doble-cuentan. El veredicto NO es juicio libre del
modelo: sale de la regla `blockers>0 -> request-changes; warnings>0 -> approve-with-changes; sino approve`.

---

### Área 1: Calidad del PR (redacción y comprensibilidad)

**La descripción mala se arregla, no se reporta.** En un PR propio (autor de `PR_META` == `gh api user -q .login`): título que no describe el cambio, body vacío, placeholder, incompleto o desactualizado respecto del diff, o referencia a la tarea faltante (`KEY-N` al inicio del título, o `Closes #N` si la entrada fue un issue de GitHub) con tarea identificable (branch, commits) → reescribirlo ahora con lo ya leído del diff y anotar `OK: descripción reescrita` en el reporte:

```bash
gh pr edit <N> --title "<título>" --body-file <archivo>   # estructura: .github/pull_request_template.md, o la mínima — Resumen, Tarea, Tipo de cambio, Cómo se probó (líneas LOCAL_CI y BROWSER_CHECK)
```

Finding solo lo que reescribir no arregla (scope mezclado, verificación en fail). En un PR ajeno no se edita: van los findings de abajo.

Evalúa el PR como documento, no el código:

1. **Título**: ¿Es claro, conciso, y describe el cambio? ¿Sigue algún patrón (conventional commits, etc)?
2. **Descripción/Body**: ¿Explica el "por qué" del cambio, no solo el "qué"? ¿Tiene contexto suficiente para que un reviewer entienda sin leer todo el diff?
3. **Referencia a la tarea**: ¿El título empieza con `KEY-N`, o el body menciona el issue (`#N`)?
4. **Scope**: ¿El PR tiene un scope razonable? (no mezcla múltiples features o fixes inconexos)
5. **Commits**: ¿Los mensajes de commit son informativos? ¿Cada commit es atómico?
6. **Verificación** (sección `PR_CHECKS`): sin línea `LOCAL_CI=pass`, con `LOCAL_CI=fail`, o con `sha=` distinto de `HEAD_SHA`, es BLOCKER. Una pantalla solo se aprueba con `BROWSER_CHECK=pass` y `specs` mayor que 0: cero pruebas ejecutadas no acredita. Un PR con `TOCA_UI=true` y `BROWSER_OK=false` es BLOCKER: ese finding ya viene en `GATE_FINDINGS`, no lo dupliques. El revisor no corre tests, build ni navegador.
7. **La prueba de navegador prueba algo** (solo con `TOCA_UI=true`): el `.e2e.ts` del diff llama `pantallaSana(page)` después de cargar y ejercita cada operación que el PR agrega o cambia. Una prueba que solo abre la página es WARNING.

En un PR ajeno, body vacío o placeholder es BLOCKER.

---

### Área 2: Calidad del código

Lee los archivos cambiados con atención. Para archivos `.svelte` y `.ts` relevantes, lee el archivo completo (no solo el diff) para entender el contexto.

> **Modo `light`:** revisar solo los hunks del diff; NO leer los archivos completos.

**Paso mecánico primero (antes del juicio LLM):** correr `check-slice.sh` sobre la rama del PR.
Valida lo que no requiere criterio: estructura del slice-spec (feature nuevo bajo `src/lib/features/`, `*.remote.ts` bajo `src/lib/`, archivo `.js` nuevo, `+page.server.ts` nuevo) y sintaxis vieja en las líneas agregadas (`load`, form actions, `use:enhance`, `$app/stores`, `on:click`, `export let`, `<slot>`, `{@const}`):

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root" 2>/dev/null || ls -d "$HOME"/.claude/plugins/marketplaces/b-pipeline* 2>/dev/null | head -1)"
bash "$PLUGIN_ROOT/skills/b2-build-feature/scripts/check-slice.sh" "$(gh pr view "$PR" --json baseRefName -q .baseRefName)"
# → SLICE_CHECK ok | SLICE_CHECK violations=<n>
```

Cada `VIOLATION` es un finding BLOCKER: cópialo con su archivo. Cada `WARNING` del script se confirma leyendo la línea; si es real, es finding WARNING.
El juicio LLM cubre lo que el script no ve (duplicación, indirección, código muerto).

**Gates mecánicos:** copiar las líneas de `GATE_FINDINGS` del contexto TAL CUAL al reporte (`(ninguno)` = sin findings). No re-derivarlas.

**Reglas de tabla** (pantallas con `@bnexchile/data-table`): `pr-context.sh` ya corrió `scripts/table-rules.sh` sobre el último commit del PR. Copia también su línea `TABLE_RULES=` al principio de una línea de esta área: con `TABLE_RULES=fail`, `verdict.sh` no deja aprobar. Las reglas, sus ejemplos y la corrección están en `references/table-rules.md`; léelo solo si hay un hallazgo o si el diff toca la consulta o la exportación de una tabla (el script no ve lo que se arma fuera de la carpeta de la pantalla).

Evalúa:

1. **Simplicidad (lente de la escalera perezosa)**: ¿El código es directo o hay sobre-ingeniería? Lente — ¿pasaron de largo un peldaño que aguantaba? (¿una abstracción nueva donde la stdlib/SvelteKit/una dep ya instalada bastaba? ¿un service layer para CRUD simple? ¿una dependencia nueva para lo que son unas líneas?). Banderas concretas:
   - **Indirección innecesaria** (el antipatrón que más molesta): `query → función → abstracción Drizzle → otra función → query`. La remote function debe hacer la query Drizzle directo; cada salto intermedio sin lógica real es WARNING.
   - **SQL-first**: PostgreSQL procesa, la página lee con `{const x = $derived(await get_x({ ...filtros }))}` dentro de una región. Cada «Señal de revisión» de `../b2-build-feature/references/sql-first.md` presente en el diff es WARNING (BLOCKER la de inyección de SQL). Excepción: la tabla de `bt1-data-table` en modo `client` con evidencia acreditada (el paquete explora la copia completa; el código de la pantalla no la procesa).
   - **Abstracción de una sola implementación**: interfaz/factory/wrapper con un solo uso → WARNING (borrarlo simplifica).
   - **Helpers que envuelven una llamada**: una función que solo reenvía a otra → inline.
   - **Prosa de más**: comentarios que explican el QUÉ (el código ya lo dice), docstrings de párrafos, comentarios que referencian el task/PR. SUGGESTION para borrarlos. Un atajo deliberado se anota en la documentación del feature, no en el código.
2. **Arquitectura colocada por feature**: ¿Los archivos están en la estructura correcta? Spec canónica (dos archivos por feature, tabla de excepciones de `src/lib`, tolerancia legacy, checklist): `../b2-build-feature/references/slice-spec.md`.
   - Todo el feature vive en su carpeta de ruta `src/routes/<feature>/`. Un feature son dos archivos: `+page.svelte` y `data.remote.ts`. Cada archivo adicional corresponde a una fila de la tabla de «Estructura» del spec; un archivo de types o un wrapper sin esa razón es WARNING
   - `+page.svelte` ES la pantalla; componentes del feature en `<Componente>.svelte` (PascalCase), nunca en `src/lib/features/`
   - Remote functions dentro de la carpeta del feature, con el layout que declara el CLAUDE.md del repo (plano o con `server/`). Ningún `*.remote.ts` bajo `src/lib/`.
   - Server-only code en `.server.ts` colocados; solo lo que usan 3+ features vive en `src/lib` (excepciones taxativas del spec: shadcn, `Region.svelte`, css, db, auth). Con dos consumidores, el segundo importa desde la carpeta del primero
   - **Tolerancia legacy**: editar un feature existente bajo `src/lib/features/` siguiendo su patrón interno NO es finding; crear un feature NUEVO ahí es BLOCKER.
   - `+page.server.ts` o `+layout.server.ts` NUEVO, `load()` o form actions agregados → BLOCKER (los datos llegan por `query`, las escrituras por `form`/`command`; el guard de página vive en `hooks.server.ts`). Un `+page.ts` nuevo solo con opciones de página (`prerender`, `ssr`) no es finding
   - **Presentación y datos separados**: `+page.svelte` sin `fetch`, SQL ni reglas de negocio; `data.remote.ts` sin nada de presentación. Lógica de negocio en el componente es WARNING
   - `README.md` del feature no es obligatorio: solo cuando hay un porqué que el código no explica
3. **Convenciones**:
   - shadcn-svelte con namespace imports (`import * as Card from ...`)
   - Lucide con deep imports (`import Plus from '@lucide/svelte/icons/plus'`)
   - snake_case para remote functions, PascalCase para componentes
   - Drizzle: query builder tipado para CRUD y listados; plantilla `sql` con valores interpolados para lo que el builder no expresa (CTE, ventanas, `filter`, `jsonb`). `sql.raw` con un valor del cliente es BLOCKER
4. **Tipos**: ¿Los tipos son adecuados? ¿Hay `any` injustificados? ¿El tipo de la pantalla sale del retorno de la query (no re-declarar interfaces a mano; con `db.execute` el tipo se declara en `data.remote.ts`)?
5. **Complejidad innecesaria**: ¿Hay código que podría ser más simple? Usar la tabla de CLAUDE.md y `../b2-build-feature/references/simplicity-ladder.md` como guía:
   - `goto()` donde bastaba un `href`
   - Resultado de una query copiado a `$state` o recalculado en JavaScript (debería venir listo de la consulta)
   - `$state` + `$effect` donde bastaba `$derived`
6. **Callers de símbolos MODIFICADOS o ELIMINADOS** (así se escapó la regresión D5): si `CHANGED_SYMBOLS` trae líneas `MODIFIED:` o `REMOVED:`, trazar los call sites de cada símbolo FUERA del diff. Con `.codegraph/` en el repo usar `codegraph_callers`; si no, `rg -n '\b<simbolo>\('`. Un call site fuera del diff que la firma nueva rompe (argumentos, retorno, contrato) es **BLOCKER** citando `archivo:linea`; para un símbolo `REMOVED:`, cualquier call site que sobrevive es **BLOCKER**. Sin líneas `MODIFIED:` ni `REMOVED:`, saltar este punto. Los hallazgos van dentro de '## 2. Calidad del Código' (sin secciones nuevas: cero impacto en parsers).

---

### Área 3: Seguridad

La tabla y la lista inline de esta área son la fuente canónica de las reglas; `references/security-checklist.md` trae ejemplos de código, el mapeo operación → permiso y el apéndice `requireAnyPermission`. Revisa CADA archivo según su clasificación (CLASSIFY_FILES) con esta tabla:

> **Modo `light`:** usar solo la tabla y la lista inline de esta área; NO leer `references/security-checklist.md`.

| Clasificación | Verificación requerida | Si falta |
| --- | --- | --- |
| LOAD_SERVER / LAYOUT_SERVER (`+page.server.ts`, `+layout.server.ts`) | archivo NUEVO: no debe existir (Área 2). Archivo antiguo editado: check de `locals.user` antes de devolver datos protegidos | BLOCKER |
| REMOTE_FUNCTION (`*.remote.ts`) | cada `query`/`form`/`command` llama `requireUser()` o `requirePermission('verbo:sustantivo')` como primera operación (formato `verbo:sustantivo`, sin roles hardcodeados) | BLOCKER |
| API_ENDPOINT (`+server.ts`) | `locals.user` o API key | BLOCKER |

En REMOTE_FUNCTION el guard no basta: un `id`/`userId`/`tenantId` del cliente usado sin restringir la consulta a la sesión es BLOCKER. Todo argumento se valida con schema (`'unchecked'` es BLOCKER). Reglas de autorización de remote functions: `../b2-build-feature/references/remote-functions.md` (sección «Autenticación y autorización»).

**Para TODO el diff**: sin secrets/API keys/passwords hardcodeados (usar `$app/env/private`); errores con `error(status, 'mensaje', { code })` (no `throw new Error()` para un error que el usuario debe ver); `handleError` no devuelve `error.message` ni el stack al cliente; sin variables mutables a nivel de módulo en `.server.ts` (data leak entre usuarios).

---

### Área 4: Anti-patrones SvelteKit

La lista inline de abajo es la fuente canónica; `references/sveltekit-antipatterns.md` trae el reemplazo de cada patrón (misma numeración). `check-slice.sh` ya reportó los mecánicos (1, 2 y parte de 5, 6 y 15): copia sus líneas, no los busques de nuevo. El script no ve `writable`, `use:accion` ni `class:x`: esos y el resto se buscan en el diff:

> **Modo `light`:** usar solo la lista inline de esta área; NO leer `references/sveltekit-antipatterns.md`.

**Datos y formularios** (BLOCKER):

1. `load()`, `+page.server.ts` o `+layout.server.ts` nuevos
2. Form actions (`export const actions`), `use:enhance`, `$app/forms`, `<form method="POST" action="?/...">`
3. `onMount` o `$effect` que trae datos; `fetch` a un endpoint propio; `+server.ts` nuevo para consumo interno
4. `form` o `command` que no refresca en el servidor las queries que afecta, o el componente que llama `.refresh()` después de escribir (dos viajes)

**En archivos SVELTE_COMPONENT** (`.svelte`):

5. Svelte 4: `on:click`, `export let`, `$:`, `<slot>`, `createEventDispatcher`, `<svelte:component>`, stores (`$app/stores`, `writable`)
6. Sintaxis reemplazada: `{@const}` (ahora `{const x = $derived(...)}`), `use:accion` (ahora `{@attach}`), `class:x` (ahora arreglo en `class`), `{#await}` para datos remotos, `pushState`/`replaceState`/`invalidateAll`
7. `await` de datos fuera de una región: en el `<script>` de la página, o en el markup sin `<Region>` ni `<svelte:boundary>` con `failed`. Un error bota la pantalla completa
8. `form.submit()` sin `try/catch`, o `command` sin `.catch(...)`: el error reemplaza la pantalla o se pierde
9. Registro cargado en un formulario con `fields.set(...)` (ahora `.for(id)` y `.as(tipo, valor)`); `name` escrito a mano en un control de un form remoto; botón de envío con `disabled={!esValido}`
10. `$effect` para computar valores o copiar estado (debería ser `$derived`); spread para actualizar estado (`{...obj, key: val}` en vez de mutar el `$state`)
11. `goto()` para navegación simple (debería ser `href`); filtro, pestaña o página sincronizados con la URL (`page.url.searchParams`, `goto('?x=…')`): deberían ser `$state`
12. shadcn y Lucide: named import de un componente con partes (`import { Card }`), `Select.Value`, `import { Plus } from 'lucide-svelte'`
13. UI nativa: `confirm()`/`alert()`, spinner o texto de carga en vez de la región con `Skeleton`, colores crudos (`text-red-500`, hex) en vez de tokens semánticos — ver `b2-build-feature/references/shadcn-ui.md`

**En archivos REMOTE_FUNCTION y TYPESCRIPT**:

14. `*.remote.ts` bajo `src/lib/`; nombre que no identifica la operación en la telemetría (`get_data`, `load_all`): debe ser `verbo_sustantivo` único
15. `$lib/...` (ahora `#lib/...` con extensión), `$env/*` y `$app/environment` (ahora `$app/env`), `json()` (ahora `Response.json`)
16. `try/catch` envolviendo `error()` o `redirect()`; `error(400, { message, code })` (ahora `error(400, 'mensaje', { code })`)
17. Filas procesadas en JavaScript (`.filter`, `.reduce`, `.sort`, sumas, porcentajes) en vez de en la consulta. En pantallas con `@bnexchile/data-table` rigen las reglas de `references/table-rules.md` (BLOCKER)

Los patrones 5 a 17 son al menos WARNING (BLOCKER si causan un bug o si `check-slice.sh` los marcó `VIOLATION`).

---

### Área 5: Funcionalidad duplicada

El PR puede introducir funciones que ya existen en el codebase con otro nombre o forma ligeramente distinta.

> **Modo `light`:** revisar solo funciones NUEVAS exportadas; saltar el barrido completo de zonas de alto riesgo.

**Zonas de alto riesgo** donde la duplicación es más frecuente:

- Utilidades y helpers (`src/lib/utils/`, `src/lib/helpers/`)
- Formateo de fechas, números, moneda
- Validación y sanitización de datos
- Funciones de logging o tracking
- Verificación de permisos y autenticación (variantes de `requireUser`, `requirePermission`)
- Construcción de queries Drizzle o transformación de datos
- Formateo de respuestas de API o errores

**Cómo detectar duplicados en el contexto del PR:**

1. Para cada función NUEVA que el PR introduce (líneas `NEW:` de `CHANGED_SYMBOLS`; las modificaciones se cubren en Área 2 punto 6), identifica su propósito semántico
2. Busca en el codebase existente funciones con propósito similar:
   - **Primario (con `.codegraph/` en el repo)**: una query `codegraph_search` por símbolo NEW (nombre + sinónimos del propósito); el grafo trae candidatos en una sola pasada
   - **Fallback (sin `.codegraph/`)**: recetas Grep:
     - Busca por nombre de función similar (ej: si el PR agrega `formatDate`, busca `format.*date`, `date.*format`, `toDateString`)
     - Busca por el patrón de operación (ej: si la función nueva hace `new Intl.DateTimeFormat`, busca otros usos de `Intl.DateTimeFormat`)
3. Si encuentras una función existente que hace lo mismo (o casi lo mismo), reporta ambas con sus ubicaciones

**Criterios de severidad:**

- **WARNING**: La función nueva duplica funcionalidad existente. El PR debería reusar la función existente o consolidar ambas.
- **SUGGESTION**: Las funciones son similares pero con diferencias justificables (distintos contextos, server vs client, etc). Sugerir considerar unificar.

**Ejemplo de reporte:**

```
WARNING: `formatDateShort()` en src/routes/reportes/reportes-utils.ts duplica
`formatFecha()` en src/lib/utils/dates.ts. Ambas formatean una fecha como "DD/MM/YYYY"
usando Intl.DateTimeFormat. Reusar la existente.
```

Si el skill `finding-duplicate-functions` está disponible, puede invocarse para un análisis más profundo de las zonas de alto riesgo del proyecto.

## Paso 4: Generar el reporte

Presenta el reporte con este formato exacto:

```markdown
# PR Review: #<NUMBER> — <TITLE>

**Autor**: <author> | **Branch**: <head> → <base> | **Archivos**: <N> | **+<additions> / -<deletions>**<!-- si REVIEW_MODE=light, agregar: --> | **modo: light**

---

## 1. Calidad del PR

<hallazgos con severidad>

## 2. Calidad del Código

<hallazgos con severidad>

## 3. Seguridad

<hallazgos con severidad>

## 4. Anti-patrones SvelteKit

<hallazgos con severidad>

## 5. Funcionalidad Duplicada

<hallazgos con severidad>

---

## Resumen

| Área          | Resultado               |
| ------------- | ----------------------- |
| Calidad PR    | <BLOCKER/WARNING/OK>    |
| Código        | <BLOCKER/WARNING/OK>    |
| Seguridad     | <BLOCKER/WARNING/OK>    |
| Anti-patrones | <BLOCKER/WARNING/OK>    |
| Duplicación   | <WARNING/SUGGESTION/OK> |

**Veredicto**: <APROBAR / APROBAR CON CAMBIOS / SOLICITAR CAMBIOS>

<si hay blockers, listar los cambios requeridos>
<si hay warnings, listar las mejoras recomendadas>

<!-- b6:verdict=approve|approve-with-changes|request-changes blockers=N warnings=M -->
```

(Con líneas `- **HUMAN**:` en el reporte, el marker lleva además el token ` human=required` — lo anexa `verdict.sh stamp`, nunca a mano.)

El marker HTML de la última línea es el **canal durable del veredicto**: queda en el comentario del PR en GitHub, sobrevive crashes de sesión, y los orquestadores (b9-close, b10-ship, b7) lo re-leen con `verdict.sh read <pr>` (lector único; cubre comentarios y reviews). Incluirlo SIEMPRE al publicar el reporte en GitHub.

**Condición humana explícita (`- **HUMAN**:`).** Cuando el review concluye que algo solo se valida manualmente (flujo que el review no pudo ejercitar: pagos reales, hardware, migración destructiva, "el detalle debe recorrerse a mano"), NO dejarlo solo en prosa — emitir una línea contable:

```
- **HUMAN**: <qué recorrer manualmente y por qué el review no pudo validarlo>
```

No altera el verdict (no es blocker ni warning), pero `verdict.sh stamp` la detecta y anexa ` human=required` al marker. Con `human=required`, b9 no fusiona: deja el PR abierto y dice el motivo en una línea. Prosa sin la línea contable es invisible para el pipeline.

**No escribir el marker a mano.** Escribir el cuerpo del reporte con findings de una
línea, guardarlo en `/tmp/pr-review-<repo>-<PR>.md` (repo = nombre del directorio del
repo, PR = número; así corridas concurrentes no se pisan), y dejar que `verdict.sh`
compute y estampe el marker desde los counts:

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root" 2>/dev/null || ls -d "$HOME"/.claude/plugins/marketplaces/b-pipeline* 2>/dev/null | head -1)"
VERDICT="$PLUGIN_ROOT/skills/b6-pr-review/scripts/verdict.sh"
# 1) estampar el marker computado
bash "$VERDICT" stamp /tmp/pr-review-<repo>-<PR>.md      # imprime B6_VERDICT ... y anexa el marker
# 2) verificar coherencia marker<->counts<->regla (exit 4 = mismatch; corregir el reporte, no el marker)
bash "$VERDICT" check /tmp/pr-review-<repo>-<PR>.md
```

`stamp` emite la línea machine-readable `B6_VERDICT verdict=... blockers=N warnings=M`; terminar el output de terminal con ella (agregando `pr=<numero>`).

## Paso 5: Publicar y entregar

Publicar siempre, sin preguntar — el archivo ya viene estampado y verificado del Paso 4:

```bash
gh pr comment <N> --body-file /tmp/pr-review-<repo>-<PR>.md
```

Ningún otro paso escribe `/tmp/pr-review-<repo>-<PR>.md`: este skill es el único productor, y el nombre lleva repo+PR para que sesiones o repos concurrentes no se pisen el reporte.

> IMPORTANTE: usar `gh pr comment`, NO `gh pr review --comment` — un review COMMENTED aparece en `--json reviews` y NO en `--json comments`, y `verdict.sh read` lee ambos, pero el canal canónico es el comentario. Además `--approve`/`--request-changes` NO funcionan sobre PRs propios (GitHub bloquea self-review) y los PRs del flujo b se crean con el token del usuario. El veredicto viaja en el marker `<!-- b6:verdict=... -->`, no en el review state de GitHub.

**Handoff obligatorio al cerrar.** Este skill corre en fork: su contexto muere acá, así que el retorno tiene que bastarse solo. Devolver, y nada más que esto:

```
B6_VERDICT ...            (la línea del Paso 4, verbatim)
reporte: /tmp/pr-review-<repo>-<PR>.md
blockers: <n> · warnings: <n>   + una línea por blocker: <archivo>:<línea> — <qué>
NEXT Skill b-pipeline:b9-close "<PR>"      (solo sin --auto y con blockers=0)
```

`NEXT` es una orden para la sesión principal, no una sugerencia: la ejecuta de inmediato, sin preguntar ni resumir antes — b9 mergea y limpia (los warnings no frenan; con `human=required` b9 deja el PR abierto y dice el motivo). Con `blockers > 0` no hay `NEXT`: el retorno son los blockers y la sesión principal se los entrega al usuario tal cual, sin re-revisar por su cuenta.

**NO pegar el reporte completo ni el diff en el retorno** — eso reintroduce en la sesión principal justo lo que el fork existe para aislar. Quien quiera profundizar lee el archivo del reporte, que ya tiene todo.

## Notas

- Si el diff es muy largo (>3000 líneas), enfoca la revisión en archivos de alto riesgo: remote functions, endpoints y componentes principales. Menciona que archivos fueron revisados superficialmente.
- Si encuentras un patrón que no está en las referencias pero es claramente problemático, repórtalo igual con una explicación.
