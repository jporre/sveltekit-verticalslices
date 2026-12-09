---
name: b3-git-commit
description: 'Commits conventional: agrupa el diff en commits lógicos y deja el working tree limpio. Al pedir commitear; lo encadenan b2/b7/b9/b10.'
allowed-tools: Bash
---

# Git Commit with Conventional Commits

## Argumentos recibidos

```text
$ARGUMENTS
```

Opcional: número de issue (ej `262` o `#262`). Si viene, agregar footer `Refs #N` al commit principal (o `Closes #N` si el usuario lo pide explícitamente — en el flujo b el `Closes` vive en el PR, no en el commit).

Opcional: identificador de una tarea de Plan (ej `CUST-42`). Si viene, el mensaje de cada commit empieza con `KEY-N ` (ej `CUST-42 feat(ventas): agregar filtro por fecha`). Sin footer `Refs`.

Tipos: feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert

## Workflow

### 1. Analyze Diff

```bash
# If files are staged, use staged diff
git diff --staged

# If nothing staged, use working tree diff
git diff

# Also check status
git status --porcelain
```

### 2. Stage Files (if needed)

If nothing is staged or you want to group changes differently, stage the files for each logical commit.

**Never commit secrets** (.env, credentials.json, private keys).

### 3. Generate Commit Message

Analyze the diff to determine:

- **Type**: What kind of change is this?
- **Scope**: What area/module is affected?
- **Description**: One-line summary of what changed (present tense, imperative mood, <72 chars)

### 4. Execute Commit

```bash
# Single line
git commit -m "<type>[scope]: <description>"

# Multi-line with body/footer
git commit -m "$(cat <<'EOF'
<type>[scope]: <description>

<optional body>

<optional footer>
EOF
)"
```

If commit fails due to hooks, fix and create NEW commit (don't amend).

### 5. Verificación final

El skill termina con el working tree limpio. Último paso:

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root" 2>/dev/null || ls -d "$HOME"/.claude/plugins/marketplaces/b-pipeline* 2>/dev/null | head -1)"
bash "$PLUGIN_ROOT/skills/b1-add-worktree/scripts/assert-clean.sh" . --fix
```

Según exit code:

- **0** → limpio, terminado. **Probar que los commits aterrizaron** — pegar la salida CRUDA de `git log --oneline -n <k>` (los k commits creados en este run) y terminar SIEMPRE con la línea machine-readable:

  ```
  B3_DONE commits=<n> head=<sha-corto>
  ```

  Si `git log` no muestra el commit prometido, el run NO terminó — jamás reportar un commit sin su SHA en la evidencia (un commit fantasma deja el tree sucio y corta el pipeline entero en el próximo preflight). Los orquestadores (b7/b9/b10) parsean esta línea igual que `B7_DONE`/`B9_MERGED`.
- **6** (código sin commitear) → los archivos listados bajo `--- CODIGO ---` pertenecen al cambio: stagearlos y commitearlos (en el commit lógico que corresponda, o un commit extra `chore: incluir archivos restantes del cambio`). Re-correr la verificación. Repetir hasta exit 0. PROHIBIDO terminar reportando éxito con exit 6.
- **7** (artefactos que `--fix` no pudo excluir, ej. tracked/staged) → reportarlos al usuario con el listado; no descartarlos.
- **2** (invocación inválida / el directorio no es repo git) → abortar reportando el error textual; no reintentar ni dar el commit por verificado.

Este gate existe porque cambios fuera del commit bloquean el worktree y detienen el flujo b completo (b9-close no puede cerrar). El productor de commits garantiza el tree limpio, no el consumidor.
