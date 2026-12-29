---
name: b4-pull-request
description: 'Crea un GitHub PR desde la branch actual con el template del repo. Usar cuando pidan abrir un PR; es el paso PR que invoca b7-issue-to-pr.'
context: fork
---

# Create Pull Request

## Argumentos recibidos

```text
$ARGUMENTS
```

> Skill `context: fork`: el subagente solo ve este `SKILL.md`. El placeholder `$ARGUMENTS` es la UNICA vía por la que los argumentos tipeados (branch, flags como `--draft`, `--body-file`, `--issue=N`, `--plan=KEY-N`, `--label`) llegan al fork — el harness los sustituye. Si aparece vacío, derivar del estado de git actual.
>
> Corre headless: nunca preguntar al usuario. Derivar cada decisión del estado git/GitHub, proceder con el default seguro y anotar cada decisión en el resumen final.

Flags soportados:

- `--draft` — crear el PR en draft.
- `--body-file <path>` — usar ese archivo como body.
- `--issue=N` — el PR cierra el issue #N: el body DEBE incluir `Closes #N` real (nunca el placeholder `#XXXX`).
- `--plan=KEY-N` — el PR implementa la tarea `KEY-N` de Plan: el título empieza con `KEY-N ` y el body no lleva `Closes #N`. Varias tareas: `--plan=KEY-N,KEY-M`.
- `--label <name>` — agregar ese label al PR via `gh pr create --label`.

## Gather Context

### 1. Identify the current branch

```bash
git branch --show-current
```

### 2. Find the base branch (NUNCA asumir `main`)

```bash
BASE=$(gh repo view --json defaultBranchRef --jq .defaultBranchRef.name)
# Fallback si gh falla: git remote show origin | grep "HEAD branch"
```

**Usar `$BASE` en TODOS los comandos siguientes** — nunca hardcodear `main`. Si la branch actual ES `${BASE}`, abortar y reportarlo en el resumen final (headless: no crear PR desde el default branch).

### 3. Analyze commits and diff relevant to this PR

```bash
git log origin/${BASE}..HEAD --oneline --no-decorate
git diff origin/${BASE}..HEAD --stat
```

## Information Gathering

Derivar de commit messages, nombre de branch (e.g., `fix/issue-123`) y archivos cambiados:

1. **Related Issue Number**: Si vino `--plan`, no hay issue de GitHub: saltar este punto. Si vino `--issue=N` en los argumentos, usarlo directo. Si no, look for patterns like `#123`, `fixes #123`, or `closes #123` in commit messages. Si no se puede determinar, usar el placeholder `#XXXX` y dejarlo anotado en el resumen final.
2. **Description**: What problem does this solve? Why were these changes made?
3. **Type of Change**: Bug fix, new feature, breaking change, refactor, cosmetic, documentation, or workflow
4. **Test Procedure**: How was this tested? What could break?

## Push Changes

Ensure all commits are pushed. Sin remote no hay PR: abortar ANTES de intentar el push.

```bash
git remote get-url origin >/dev/null 2>&1 || { echo "B4_ABORT sin remote origin — crear con: gh repo create --source . --push"; exit 1; }
git push origin HEAD
```

Si el remoto rechaza por divergencia:

```bash
git push origin HEAD --force-with-lease
```

## Create the Pull Request

**IMPORTANT**: Read and use the PR template at `.github/pull_request_template.md`. The PR body format must **strictly match** the template structure.

**Si vino `--body-file`**: el archivo es el body completo. Usarlo tal cual, sin template; solo agregar `Closes #N` si vino `--issue=N` y el archivo no lo trae.

**Si el template NO existe en el repo**: usar estructura minima — `## Resumen`, `Closes #N` (omitir con `--plan`), `## Tipo de cambio`, `## Como se probo` — y anotarlo en el resumen final.

**Líneas `LOCAL_CI=...` y `BROWSER_CHECK=...`**: si quien llama las entrega (en el body o en los argumentos), van en el body tal cual, cada una en una línea propia. Son la evidencia de pruebas del PR. Nunca inventarlas ni editarlas.

When filling out the template:

- Replace `#XXXX` with the actual issue number, or keep as `#XXXX` if no issue exists (for small fixes). Con `--plan`, borrar la línea `Closes #XXXX`.
- Fill in all sections with relevant information gathered from commits and context
- Mark the appropriate "Type of Change" checkbox(es)
- Complete the "Pre-flight Checklist" items that apply

### Title

Resumen corto del cambio, derivado de los commits. Con `--plan=KEY-N,KEY-M`, el título empieza con los identificadores: `KEY-N KEY-M resumen`. b9 usa ese prefijo para cerrar las tareas en Plan.

### Create PR with gh CLI

Si vino `--body-file`, usar ese archivo directo; si no, escribir el body a un archivo temporal único (`mktemp`) y borrarlo después de crear el PR.

```bash
gh pr create --title "PR_TITLE" --body-file "${BODY_FILE}" --base "${BASE}" --draft --label auto-pr-bot
```

Incluir `--draft` y `--label` solo si vinieron en los argumentos.

## Error Handling

1. **No commits ahead of base (`${BASE}`)**: abortar y reportarlo en el resumen final.
2. **Branch not pushed**: push the branch first: `git push -u origin HEAD`.
3. **PR already exists**: obtener la URL con `gh pr view`, no crear otro; reportar la URL existente y anotar la decision.
4. **Merge conflicts**: abortar y reportar el conflicto en el resumen final.

## Summary Checklist

Before finalizing, ensure:

- [ ] All commits are pushed
- [ ] Related issue number is identified, or placeholder is used (con `--plan`: título empieza con `KEY-N `, sin `Closes`)
- [ ] PR description follows the template exactly (or minimal structure, noted)
- [ ] Appropriate type of change is selected
- [ ] PR URL reported como valor de retorno del fork, junto con placeholders y decisiones anotadas
