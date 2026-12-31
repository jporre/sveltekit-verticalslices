---
name: b10-ship
description: 'Lote de tareas de Plan (una iniciativa o una lista `KEY-N`) hasta el merge, con subagentes en paralelo y la sesión como coordinador. También la salida a producción (bump de versión). Una sola tarea es b7.'
allowed-tools: Bash, Read, Write, Skill, Agent
---

# b10 — lote coordinado

La sesión es el coordinador. El flujo es **coordinador → implementadores en paralelo → prueba en navegador → revisores → merge**. El coordinador reparte, prueba cada PR en el navegador, encarga la revisión, fusiona, verifica una vez y cierra. No implementa tareas grandes y no delega tareas chicas.

Cada paso mecánico es un script con una línea final que el coordinador lee (`LOCAL_CI=`, `BROWSER_CHECK=`, `B6_VERDICT`). El coordinador no lee diffs ni logs completos: lee esas líneas y, ante una falla, las últimas líneas que el script imprime.

Plan es la fuente de verdad: qué hay que hacer, en qué estado está y qué espera a una persona. El PR tiene el código, la revisión y la evidencia de pruebas. El repo tiene `.b-pipeline/project.json` (clave `plan`: MCP, clave del proyecto e ids de columna; si falta, se crea como dice b7, paso 1).

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root")"
```

## Entrada

`$ARGUMENTS` = `--iniciativa=<id>` o una lista `KEY-N KEY-M …`. Texto libre = indicaciones del usuario.

Un pedido de lote ya autoriza terminar: merge, limpieza y cierre en Plan sin volver a preguntar.

## 1. Leer el lote

- Iniciativa: `list_issues` con `projectKey` e `initiativeId`. Lista: un `get_issue_by_number` por tarea.
- Descarta las que están en una columna `completed` o `canceled`. Para una tarea en «Needs info», lee sus comentarios una vez (`list_issue_activity` con `filter: "comments"`): con respuesta nueva entra al lote; sin respuesta se descarta.
- Una tarea con enlace `blocked_by` a otra del lote va después de esa.
- Guarda cada tarea en `.b7/lote/<KEY-N>.md` (título, descripción, checklist). Ese archivo es lo que lee el implementador. No releas Plan después.

Si una tarea no dice qué se quiere o cómo se comprueba, y no hay una lectura razonable: muévela a «Needs info» con la pregunta exacta (`update_issue` + `add_comment`) y sigue con las demás. Una tarea en «Needs info» no detiene el lote.

## 2. Repartir

- Un carril por carpeta de feature. Dos tareas que tocan la misma carpeta van al mismo carril, en orden.
- Una tarea chica (un archivo, sin test nuevo) la hace el coordinador. No se delega.
- Máximo 6 carriles a la vez. Con más tareas: segunda tanda cuando termine la primera.
- Antes de crear worktrees, si el lote toca pantallas: `bash "$PLUGIN_ROOT/scripts/browser-check.sh" . --crear` en el repo principal. Si creó archivos, o falta `@playwright/test`, esa preparación es el primer PR del lote: lo hace el coordinador y se fusiona antes de repartir (`b2-build-feature/references/prueba-navegador.md`, sección «Preparación del repo»).
- Por carril, desde el repo principal: `bash "$PLUGIN_ROOT/skills/b1-add-worktree/scripts/setup-worktree.sh" "<feat|fix>/<KEY-N>-<slug>" --headless`.
- Plan, una llamada a la vez y solo desde el coordinador: `update_issue` de cada tarea repartida a `plan.columns.started` (con `startDate` si está vacía). Si el lote es una iniciativa: `update_initiative` con `status: "active"`.

Antes de fusionar nada, guarda la base del lote: `BASE_LOTE=$(git rev-parse "origin/$(git symbolic-ref --short refs/remotes/origin/HEAD | sed 's#origin/##')")`.

## 3. Implementar en paralelo

Un `Agent(subagent_type="general-purpose", model="sonnet")` por carril, todos en un solo mensaje. El modelo se declara siempre: un subagente sin modelo hereda el del coordinador.

El encargo es corto y apunta a archivos. Plantilla:

```
Worktree: <ruta absoluta>. Rama: <rama>.
Tareas, en este orden: <ruta .b7/lote/KEY-N.md> [, …]
Reglas: lee y cumple <PLUGIN_ROOT>/skills/b7-issue-to-pr/references/carril.md. Guía de construcción: <PLUGIN_ROOT>/skills/b2-build-feature/SKILL.md.
Entrega: un PR con título "KEY-N[, KEY-M] resumen" y la prueba de navegador (<feature>.e2e.ts) de cada pantalla que tocas. No corres el navegador: lo corre el coordinador. Tu mensaje final es el reporte que define carril.md.
Entregas trabajo terminado. No dejes una lista de cosas para otro.
```

## 4. Probar en el navegador

Lo hace el coordinador, por PR, apenas llega el reporte de su implementador. Una corrida a la vez (el script comparte candado con `local-ci.sh`):

```bash
bash "$PLUGIN_ROOT/scripts/browser-check.sh" <worktree> --pr <PR>
```

- `BROWSER_CHECK=pass` → el PR pasa a revisión (paso 5). No esperes a los demás PR: lanza su revisor y sigue con la prueba del siguiente.
- Una pantalla con tabla usa `@bnexchile/data-table` por medio de `bt1-data-table`. Su prueba cuenta solo con `specs` mayor que 0: `BROWSER_CHECK=pass specs=0` (`motivo=sin-interfaz` o `sin-pantallas`) no acredita la pantalla. Si todas las pruebas quedan saltadas, la línea sale con `fail` y `motivo=sin-pruebas-ejecutadas`.
- `BROWSER_CHECK=fail`, o `motivo=sin-spec` → devuelve al mismo implementador las líneas que imprimió el script y la ruta de `log=`. El implementador corrige, hace commit, corre `local-ci.sh . cambio` y push; el coordinador prueba de nuevo. Después de dos vueltas sin verde, el coordinador corrige.
- `motivo=sin-interfaz` → el PR no toca pantallas; pasa a revisión.

## 5. Revisar

Por PR, un revisor independiente: `Agent(subagent_type="general-purpose", model="opus")` con este encargo:

```
Lee y sigue <PLUGIN_ROOT>/skills/b6-pr-review/SKILL.md con argumentos "<PR> --auto --light".
No corras tests, build ni navegador: la evidencia son las líneas LOCAL_CI y BROWSER_CHECK del cuerpo del PR.
Responde solo la línea B6_VERDICT y, si blockers>0, una línea por blocker con archivo y causa.
```

`blockers>0` → el mismo implementador (o el coordinador si es chico) arregla en ese PR, el coordinador repite la prueba en navegador (la línea `BROWSER_CHECK` debe ser del último commit del PR), y el revisor mira de nuevo, una vez. Los avisos menores se arreglan en ese PR o se rechazan con una razón. Ningún hallazgo se convierte en tarea ni en PR aparte.

## 6. Fusionar y verificar una vez

Fusiona en serie los PR con `blockers=0`: `gh pr merge <PR> --squash --delete-branch`. No corras CI entre un merge y otro. Un conflicto aditivo (CHANGELOG, listas) se resuelve en el momento; un conflicto de lógica vuelve a su carril.

Con todo fusionado, una sola verificación sobre la rama principal actualizada:

```bash
git pull --ff-only && CI_BASE="$BASE_LOTE" bash "$PLUGIN_ROOT/scripts/local-ci.sh" . integracion
CI_BASE="$BASE_LOTE" bash "$PLUGIN_ROOT/scripts/browser-check.sh" .      # las pantallas del lote, ya integradas
```

`LOCAL_CI=fail` o `BROWSER_CHECK=fail` → el coordinador arregla en un PR de corrección y repite. No se abre una tarea para eso.

## 7. Cerrar en el mismo turno

Por tarea terminada, desde el coordinador y de a una llamada:

1. `update_checklist_item` con `done: true` solo en los ítems que el PR comprueba.
2. `add_comment`: máximo tres frases, lenguaje de negocio, sin rutas ni código, con el link al PR.
3. `update_issue` con `columnId` = `plan.columns.completed`.

Lo que un carril dejó como pregunta para una persona: `update_issue` a `plan.columns.needs_info` + `add_comment` con la pregunta, quién responde, qué quedó hecho y cómo se retoma. Si la pregunta no pertenece a ninguna tarea del lote: `create_issue` en esa columna, con `initiativeId` del lote.

Si todas las tareas de la iniciativa quedaron en `completed`: `update_initiative` con `status: "completed"`.

Limpieza, desde el repo principal: `bash "$PLUGIN_ROOT/skills/b9-close/scripts/cleanup-worktree.sh" <ruta del worktree> --branch <rama>` por worktree, ramas locales borradas, ningún proceso en segundo plano, `git status` limpio en el repo principal.

## 8. Reporte

Una tabla: tarea, estado (`completed` | `needs-info` | `omitida`), PR. Después las líneas `LOCAL_CI=...` y `BROWSER_CHECK=...` de la verificación integrada. Después, una línea por tarea en «Needs info» con su pregunta. Nada más: sin recomendaciones, sin ofertas, sin «próximos pasos».

```
B10_DONE lote=<iniciativa|n tareas> completed=<n> needs_info=<n> prs=<n> ci=<pass|fail> navegador=<pass|fail>
```

## Salida a producción

Solo cuando el usuario pide publicar una versión, desplegar a producción o hacer un release. Nunca dentro de un lote.

```bash
bash "$PLUGIN_ROOT/scripts/local-ci.sh" . golive        # suite completa y build; una a la vez por máquina
```

Con `LOCAL_CI=pass nivel=golive`: el paso de versión del repo (por ejemplo `pnpm version patch`) y su script de imagen. El script de imagen del repo empieza con `bash "$PLUGIN_ROOT/scripts/local-ci.sh" . --verde golive || exit 1`: sin verde de ese árbol no se publica. Un commit que solo cambia `"version"` hereda el verde de su padre.

## Qué no hace b10

- No lanza coordinadores dentro de un carril. No lanza más de un revisor por PR.
- No corre `golive` ni la suite completa para fusionar un lote.
- No fusiona un PR que toca pantallas sin `BROWSER_CHECK=pass` de su último commit.
- No corre dos pruebas de navegador a la vez, ni delega el navegador a un subagente.
- No pregunta «¿fusiono?» ni «¿sigo?» después de un pedido de lote.
- No escribe en Plan desde subagentes ni en paralelo.
