---
name: b9-close
description: 'ENTRADA para terminar un PR: sincroniza lo pendiente, corre la revisión si falta, fusiona, cierra la tarea en Plan (o sus issues de GitHub) y limpia worktree y rama ("revisa el PR N", "fusiona el PR N", "cierra la tarea KEY-N", "limpia el worktree").'
allowed-tools: Bash, Read, Skill, Agent
---

## Argumentos recibidos

```text
$ARGUMENTS
```

Acepta: tarea de Plan (`KEY-N`), número de issue de GitHub (`121`), número de PR (`#170` o `pr 170`), nombre de rama (`feat/KEY-N-...`), o nada (usa la rama del worktree actual). El primer token decide cómo se resuelve. Un flag `--merge`, `--rebase` o `--squash` fija la estrategia de fusión.

---

# b9-close — fusionar el PR, cerrar la tarea y limpiar

> **Multi-harness:** en pi, `Agent(subagent_type=…)` es la tool `subagent` y `Skill(bN-…)` es un `read` del SKILL.md de ese skill. Tabla completa: README § *Instalación alternativa: pi*.

b9 deja el PR fusionado, la tarea cerrada y el árbol limpio. No revisa código: eso es de `b6-pr-review`.

Pedir revisar o cerrar un PR es pedir terminarlo. Lo pendiente se commitea y se sube, la revisión que falta se corre, y con revisión limpia se fusiona y se limpia. Solo frena lo que b9 no resuelve solo: blockers, un conflicto de lógica, `human=required`, o que nadie pidió fusionar.

## PASO 0: Resolver PR, rama, worktree y tarea

Desde el repo principal:

```bash
REPO_MAIN="$(git rev-parse --show-toplevel)"
ARG="<primer-token-de-$ARGUMENTS>"
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root" 2>/dev/null || ls -d "$HOME"/.claude/plugins/marketplaces/b-pipeline* 2>/dev/null | head -1)"
. "$PLUGIN_ROOT/scripts/lib.sh"

# KEY-N: el PR cuyo título empieza con "KEY-N ".
pr_by_title() { gh pr list --state "$2" --limit 100 --json number,title --jq "[.[] | select(.title | startswith(\"$1 \"))] | (.[0].number // empty)"; }
# #N de GitHub: bp_find_pr busca "Closes #N" en el cuerpo. Nunca gh search a mano: un falso positivo fusiona el PR equivocado.
# PR (#N / "pr N"): directo.   Rama: gh pr list --head <rama>.   Sin argumento: la rama actual.
PR=$(pr_by_title "$ARG" open); [ -z "$PR" ] && PR=$(bp_find_pr "$ARG" open)

# Si no hay PR abierto, buscar uno ya fusionado (una corrida anterior cortada a mitad de la limpieza) y saltar a PASO 6.
[ -z "$PR" ] && PR=$(pr_by_title "$ARG" merged); [ -z "$PR" ] && PR=$(bp_find_pr "$ARG" merged)
[ -z "$PR" ] && { echo "ABORT: no encontré PR (abierto ni fusionado) para '$ARG'"; exit 1; }

BRANCH=$(gh pr view "$PR" --json headRefName --jq .headRefName)
TASK=$(gh pr view "$PR" --json title --jq .title | grep -oE '^[A-Z][A-Z0-9]*-[0-9]+' || true)
ISSUES=$(gh pr view "$PR" --json body --jq .body | grep -oiE 'closes #[0-9]+' | grep -oE '[0-9]+' | sort -un)
WORKTREE=$(git worktree list --porcelain | awk -v b="refs/heads/$BRANCH" '/^worktree /{wt=$2} $0=="branch "b{print wt}')
echo "PR=#$PR BRANCH=$BRANCH TASK=${TASK:--} ISSUES=$(echo $ISSUES | tr ' ' ,) WORKTREE=${WORKTREE:--}"
```

Sin worktree (PR creado a mano) se sigue igual; solo no hay limpieza local.

## PASO 1: Sincronizar el worktree

Solo si existe `$WORKTREE`. La fusión debe incluir todo el trabajo: un cambio suelto o un commit sin subir se pierde sin aviso.

```bash
bash "$PLUGIN_ROOT/skills/b1-add-worktree/scripts/assert-clean.sh" "$WORKTREE" --fix
```

- **exit 6** (código sin commitear): `Skill b-pipeline:b3-git-commit` desde el worktree. Antes de seguir, comprueba la línea `B3_DONE commits=<n> head=<sha>`, `assert-clean.sh "$WORKTREE"` con exit 0, y después del push `git -C "$WORKTREE" rev-list --count @{u}..HEAD` igual a 0. Si algo falla, aborta con el diagnóstico.
- **exit 7** (artefactos persistentes): se reporta, no bloquea.

```bash
git -C "$WORKTREE" push origin "$BRANCH"   # siempre: no dependas de origin/<rama> local, puede estar desactualizado
```

Si este paso subió commits nuevos, anota `SYNCED=1`.

## PASO 2: Estado del PR y conflictos

```bash
gh pr view "$PR" --json number,title,isDraft,mergeable,mergeStateStatus,headRefOid
```

`mergeable != "MERGEABLE"` → rebase sobre la rama principal en el worktree. Un conflicto aditivo (los dos lados agregan líneas) se resuelve conservando ambos lados. Un conflicto en la misma lógica es una decisión real: se informa una vez, con los dos cambios y una recomendación, y b9 para. Después del rebase: `git -C "$WORKTREE" push --force-with-lease origin "$BRANCH"` y `SYNCED=1`. Sin worktree no hay rebase: se informa el conflicto y b9 para.

## PASO 3: Evidencia de pruebas

```bash
HEAD_SHA=$(gh pr view "$PR" --json headRefOid --jq .headRefOid)
gh pr view "$PR" --json body --jq .body | grep -o 'LOCAL_CI=.*' | tail -1
```

La evidencia es la línea `LOCAL_CI=pass` del cuerpo del PR, con `sha=` igual a `$HEAD_SHA`. Si falta o el `sha` no coincide, corre una vez:

```bash
bash "$PLUGIN_ROOT/scripts/local-ci.sh" "$WORKTREE" cambio
```

y agrega su última línea al cuerpo (`gh pr view "$PR" --json body --jq .body`, sumar la línea, `gh pr edit "$PR" --body-file <archivo>`). `LOCAL_CI=fail` se arregla en el PR: commit, push y de nuevo este paso.

Si el PR toca un `.svelte` o un `*.remote.ts`, la segunda evidencia es la línea `BROWSER_CHECK=pass` con `sha=` igual al inicio de `$HEAD_SHA`. Si falta o el `sha` no coincide (commits o rebase posteriores), corre una vez, con todo en commit y push:

```bash
bash "$PLUGIN_ROOT/scripts/browser-check.sh" "$WORKTREE" --pr "$PR"     # escribe la línea en el PR
```

`BROWSER_CHECK=fail` se arregla en el PR igual que `LOCAL_CI=fail`. Una pantalla con `@bnexchile/data-table` necesita además `TABLE_RULES=pass` en su revisión (`table-rules.sh`, vía b6): con `TABLE_RULES=fail` el PR no se aprueba y no se fusiona. No se leen checks de GitHub. Sin worktree y sin evidencia válida, el PR queda abierto con `motivo=sin-evidencia`.

## PASO 4: Revisión

```bash
bp_b6_verdict "$PR"   # lector único del marcador; no lo parsees a mano
# exit 0 → B6_VERDICT verdict=.. blockers=N warnings=M human=required|no pr=P
# exit 3 → no hubo revisión
```

- **exit 3**: corre `Skill b-pipeline:b6-pr-review "<PR> --auto"` sin preguntar y vuelve a leer el veredicto. Nunca se fusiona sin revisión.
- **Frescura**: con `SYNCED=1` la revisión no cubre los commits nuevos. Corre `Skill b-pipeline:b6-pr-review "<PR> --auto --light"`. Excepción por ruta exacta: si `git -C "$WORKTREE" diff --name-only <sha-del-marcador-b6>..HEAD` toca solo `CHANGELOG.md`, `.b7/**` o `docs/**`, la revisión sigue válida.
- **`blockers > 0`**: b9 para y entrega los blockers. No los parchea.

## PASO 5: Decisión

Hay dos casos:

- **El usuario pidió en esta sesión revisar, cerrar, fusionar o enviar** (directo, por el `NEXT` de b6, o a través de b7 o b10): se fusiona con `blockers=0`, sin preguntar.
- **Nadie lo pidió** (corrida sin usuario): el PR queda abierto y el reporte dice `pr-open`.

Con `human=required` no se fusiona en ningún caso: el PR queda abierto y el reporte da el motivo en una línea. Los warnings no frenan: van al reporte.

Estrategia: el flag del usuario gana; si no hay, la del historial del repo.

```bash
bash "$PLUGIN_ROOT/skills/b9-close/scripts/merge-strategy.sh"   # MERGE_STRATEGY=squash|rebase|merge MERGE_STRATEGY_SRC="8/10 PRs recientes"
```

## PASO 6: Fusión

```bash
gh pr ready "$PR"                                          # un draft no se fusiona
gh pr merge "$PR" --"$MERGE_STRATEGY" --delete-branch
gh pr view "$PR" --json state,mergedAt --jq '{state,mergedAt}'   # state == MERGED
```

Si la fusión falla (por ejemplo, protección de rama), reporta el motivo exacto de `gh` y para. Nunca fuerces.

## PASO 7: Limpieza local

Solo si existe `$WORKTREE`. Si `$WORKTREE` es el repo principal, corre igual `assert-clean`, y en vez de `cleanup-worktree.sh` cambia a la rama principal, `pull --ff-only` y `git branch -D "$BRANCH"`.

```bash
[ -f "$WORKTREE/.b7/dev-server.pid" ] && kill "$(cat "$WORKTREE/.b7/dev-server.pid")" 2>/dev/null || true
bash "$PLUGIN_ROOT/skills/b1-add-worktree/scripts/assert-clean.sh" "$WORKTREE" --fix
```

- **exit 6** (quedó código fuera de la fusión): rama de rescate, nunca descartar.

  ```bash
  TS=$(date +%Y%m%d-%H%M)
  git -C "$WORKTREE" add -A
  git -C "$WORKTREE" commit -m "rescue: cambios sin commitear al cerrar PR #${PR}"
  git -C "$WORKTREE" push origin "HEAD:rescue/${BRANCH##*/}-${TS}" || {
    echo "ABORT: falló el push del rescate; no se borra el worktree"; exit 1; }
  ```

  Reporta la rama de rescate en forma destacada y sigue.
- **exit 0**: sigue.
- **exit 7**: sigue. Si los artefactos están versionados, `cleanup-worktree.sh` sale con 1 y se resuelve a mano.

```bash
bash "$PLUGIN_ROOT/skills/b9-close/scripts/cleanup-worktree.sh" "$WORKTREE" --branch "$BRANCH"
# exit 6 = código sin commitear (faltó el rescate)   exit 1 = no removible; resolver a mano, sin forzar
DEFAULT_BRANCH="$(bp_default_branch)" && {
  git -C "$REPO_MAIN" checkout "$DEFAULT_BRANCH" 2>/dev/null || true
  git -C "$REPO_MAIN" pull --ff-only
}
```

## PASO 8: Cerrar la tarea y reportar

**Cierre en Plan (camino principal).** La tarea es el `KEY-N` con que empieza el título del PR. Con el bloque `plan` de `.b-pipeline/project.json`, de a una llamada:

1. `get_issue_by_number` (`projectKey`, `sequenceNumber`): da el id interno y los checklists.
2. `update_checklist_item` con `done: true` en cada ítem que el PR comprueba. Un ítem que no se cumplió no se marca: se hace ahora, o la tarea va a `plan.columns.needs_info` con el comentario de cuatro datos y no se cierra.
3. `add_comment`: máximo tres frases, lenguaje de negocio, sin rutas ni código, con el link al PR.
4. `update_issue` con `columnId` = `plan.columns.completed`.

Sin bloque `plan` o sin `KEY-N` en el título: `Plan: n/a` en el reporte y el cierre sigue. Un error del MCP no deshace la fusión: se reporta en una línea, con la llamada exacta que falló.

**Issues de GitHub.** `Closes #N` los cierra al fusionar. Comprueba cada uno:

```bash
for i in $ISSUES; do
  [ "$(gh issue view "$i" --json state --jq .state)" = CLOSED ] || gh issue close "$i" --comment "Cerrado por #$PR"
done
```

Reporte. Termina siempre con la línea para máquinas:

```
=== PR #<N> CERRADO ===
Fusión:       <MERGE_STRATEGY> a la rama principal (<sha corto>)
Tarea:        KEY-N completed | n/a
Issues:       #<i1>, #<i2> CLOSED | n/a
Worktree:     removido (<ruta>) | n/a
Rescate:      rescue/<rama>-<ts> | n/a
Warnings b6:  <M>, uno por línea | 0

B9_MERGED pr=<N> sha=<sha-corto> task=<KEY-N|-> issues=<i1,i2|->
```

Si el PR queda abierto (PASO 5), la última línea es `B9_PR_OPEN pr=<N> motivo=<sin-pedido|human-required|blockers|conflicto|sin-evidencia>`, y ni la tarea ni el worktree se tocan.

## Reglas

- Un número solo es el issue #N de GitHub. `KEY-N` es la tarea de Plan.
- No corras build ni check aquí: eso ya lo hizo `local-ci.sh`. b9 solo cierra.
- Un merge local sin PR queda fuera de b9: se hace a mano.
