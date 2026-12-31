---
name: b7-issue-to-pr
description: 'Una tarea → un PR revisado. La tarea es `KEY-N` de Plan o `#N` de GitHub. Con "resuelve", "termina" o "cierra" también fusiona, limpia y cierra la tarea. Varias tareas a la vez es b10-ship.'
allowed-tools: Bash, Read, Edit, Write, Skill
effort: medium
---

# b7 — una tarea, un PR

Corre en el hilo de la sesión, sin `context: fork`: este skill escribe en Plan y esas escrituras salen del hilo principal.

**Argumentos recibidos:** `$ARGUMENTS`. Primer token = tarea. `CUST-481` es de Plan; `481` o `#481` es de GitHub. El resto es texto libre con indicaciones del usuario. Sin tarea: pide el identificador y nada más.

## Regla de cierre

Terminar es: código en commit, push, PR revisado y, si se pidió terminar, merge, worktree borrado y tarea cerrada en Plan. El mensaje final no trae «próximos pasos», ofertas ni preguntas sobre algo ya decidido.

Ante cada cosa que falte aplica una pregunta: **¿puedo terminar esto ahora, con el acceso de esta sesión, sin que una persona responda o haga algo?**

- Sí → se hace ahora, en este PR.
- No, pero hay una opción razonable que `git revert` deshace → se toma y se informa en una línea.
- No, y decide una persona (alcance nuevo, acción destructiva o hacia afuera, regla de negocio, credencial) → paso 2.

## Pasos

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root")"
```

### 1. Leer la tarea (una llamada)

- Plan: `get_issue_by_number` con `projectKey` y `sequenceNumber`. La respuesta trae descripción, checklists y el id interno. Los comentarios se leen solo si la tarea estuvo en «Needs info» o la descripción remite a ellos: `list_issue_activity` con `filter: "comments"`, una vez. No llames `list_projects` ni `get_project`: los ids de columna están en `.b-pipeline/project.json`, clave `plan.columns`.
- GitHub: `gh issue view <N> --json number,title,body,comments,labels`.

No releas la tarea durante el trabajo.

Si `.b-pipeline/project.json` no tiene la clave `plan`, créala una vez con una llamada `get_project` y haz commit del archivo:

```json
"plan": { "mcp": "plan", "key": "CUST",
  "columns": { "backlog": 7, "needs_info": 42, "unstarted": 8, "started": 9, "completed": 10, "canceled": 11 } }
```

`needs_info` es la columna cuyo nombre cumple `^needs[ ._-]?info$` sin distinguir mayúsculas. Las demás se eligen por `stateType`, sin contar esa. Si el proyecto no tiene esa columna: `create_column` con `name: "Needs info"` y `stateType: "backlog"`.

### 2. ¿Falta información que solo una persona tiene?

Solo si se cumplen las cinco condiciones: el bloqueo es externo; ya buscaste la respuesta en el repo y en la tarea; no hay opción razonable y reversible; todo lo que no depende de la respuesta está hecho; puedes escribir la pregunta exacta.

Entonces, en Plan: `update_issue` con `columnId` = `plan.columns.needs_info` y `add_comment` con cuatro datos: la pregunta exacta, quién la responde, qué quedó hecho (con el link al PR si existe) y cómo se retoma. En GitHub: `gh issue comment` con lo mismo y el label `needs-info`. No esperes la respuesta. Termina con `status=needs-info`.

Si una parte de la tarea sí se puede hacer, hazla primero (pasos 3 a 7) y deja la pregunta al final.

### 3. Iniciar

Plan: `update_issue` con `columnId` = `plan.columns.started`, y `startDate` de hoy si está vacía. No cambies `estimateMinutes`.

```bash
bash "$PLUGIN_ROOT/skills/b1-add-worktree/scripts/setup-worktree.sh" "<feat|fix>/<KEY-N>-<slug-corto>" --headless   # desde el repo principal
```

El worktree queda en `<carpeta padre>/worktrees/<KEY-N>-<slug-corto>`. Desde aquí toda escritura va a ese directorio.

### 4. Implementar

Lee `references/carril.md` y cúmplelo. Para el cómo: `$PLUGIN_ROOT/skills/b2-build-feature/SKILL.md` (una pantalla son dos archivos: `+page.svelte` y `data.remote.ts`; sin `load` ni form actions; cada bloque de datos en su región; prueba de navegador junto a la pantalla). Una tabla de datos se arma con `@bnexchile/data-table` por medio del skill `bt1-data-table`: nunca se copian componentes de tabla al repo. Respeta el layout que el repo ya usa.

Mientras editas corre solo los tests de los archivos tocados: `pnpm test:unit related --run <archivos>`.

### 5. Commit y verificación, una vez

```bash
# Skill(b-pipeline:b3-git-commit) — mensaje: "KEY-N resumen del cambio"
bash "$PLUGIN_ROOT/scripts/local-ci.sh" "$WORKTREE" cambio     # límite de 10 minutos
bash "$PLUGIN_ROOT/scripts/browser-check.sh" "$WORKTREE"       # navegador real, solo las pantallas tocadas
```

- Si el cambio toca una pantalla con `@bnexchile/data-table`, corre además `bash "$PLUGIN_ROOT/skills/b2-build-feature/scripts/check-slice.sh"` desde la carpeta de la aplicación (`SLICE_CHECK ok`) y `bash "$PLUGIN_ROOT/skills/b6-pr-review/scripts/table-rules.sh" "$WORKTREE"` (`TABLE_RULES=pass`). `check-slice.sh` rechaza una tabla hecha a mano; `table-rules.sh` rechaza orden, filtro o suma en el navegador. Las dos son arreglos del mismo PR.
- `LOCAL_CI=pass` y `BROWSER_CHECK=pass` → paso 6. Guarda las dos líneas completas.
- `BROWSER_CHECK=fail` → la salida trae la aserción que falló. Corrige la pantalla, haz commit y corre los dos comandos de nuevo. `motivo=sin-spec`: falta el `.e2e.ts` de una carpeta tocada; escríbelo. `motivo=sin-playwright`: prepara el repo como dice `b2-build-feature/references/prueba-navegador.md` (sección «Preparación del repo»), en este mismo PR.
- `motivo=sin-interfaz` → el cambio no toca pantallas; la línea queda en `pass` y va igual al PR.
- `LOCAL_CI=fail` → las últimas líneas de la salida traen el error. Arregla, haz commit y corre de nuevo. Si el mismo error vuelve después de dos arreglos, cambia de enfoque.
- `motivo=sin-ci.sh` → el repo no tiene CI. Crea `ci.sh` en la raíz desde `$PLUGIN_ROOT/templates/ci.sh`, ajústalo a los scripts de `package.json`, inclúyelo en el PR y corre de nuevo.

No corras build ni la suite completa de e2e. Eso es de la salida a producción (b10, sección «Salida a producción»).

### 6. PR y revisión

Escribe el cuerpo en `.b7/pr-body.md`: qué cambia y por qué (lenguaje de negocio), cómo se probó, y las líneas `LOCAL_CI=...` y `BROWSER_CHECK=...`.

```
Skill(b-pipeline:b4-pull-request "--plan=<KEY-N> --body-file .b7/pr-body.md")      # GitHub: "--issue=<N> --body-file ..."
Skill(b-pipeline:b6-pr-review "<PR> --auto --light")
```

`B6_VERDICT ... blockers=N` con N > 0: arregla en el mismo PR, commit, `local-ci.sh "$WORKTREE" cambio`, `browser-check.sh "$WORKTREE" --pr <PR>` (actualiza la línea en el PR; la de `LOCAL_CI` se actualiza con `gh pr edit`), push, y revisa una vez más. Los avisos menores se arreglan o se rechazan con una razón en el PR; no se convierten en tareas.

### 7. Cerrar

- El usuario pidió terminar ("resuelve", "termina", "cierra", "merge", "envía"): `Skill(b-pipeline:b9-close "<PR>")`. b9 fusiona, borra el worktree y la rama, y cierra la tarea en Plan con su comentario.
- El usuario pidió solo el PR: la tarea queda en `started`. Dilo en una línea con la URL.

Última línea, siempre:

```
B7_DONE task=<KEY-N|#N> pr=<url|none> status=<merged|pr-open|needs-info|failed>
```

## Qué no hace b7

- No pregunta si hace commit, push o PR: son parte del encargo.
- No crea tareas nuevas, salvo una en la columna «Needs info» cuando la pregunta no pertenece a la tarea en curso.
- No escribe datos técnicos en Plan (rutas, código, nombres de archivos).
- No usa `--no-verify`, no fusiona un PR con `blockers>0`, no toca producción.
