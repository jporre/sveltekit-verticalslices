# b-pipeline

A dual-harness agent plugin ([Claude Code](https://claude.com/claude-code) and [pi](https://pi.dev)) that takes a task from **Plan** (the Itsaplan tracker) to a merged pull request — **read the task → isolated worktree → build → CI `cambio` → PR → review → merge → task closed in Plan** — by chaining a set of small, focused skills.

It is built for **SvelteKit** projects (Remote Functions, Svelte 5 runes, Drizzle, shadcn-svelte). The agent finishes what it can finish with the access of the session, and it asks a person only for a real decision.

> A task is `KEY-N` in Plan (MCP `plan`). A GitHub issue `#N` is still accepted as input.

---

## 1. The flow

```text
One task    →  b7:  read in Plan → worktree → build → ci «cambio» → PR → review → (merge and close with b9)
A batch     →  b10: read the batch in Plan → lanes with subagents → one reviewer per PR → serial merges
                    → one «integracion» check → close in Plan and clean up
Go-live     →  b10, section «Salida a producción»: ci «golive» → the repo's version bump → image script
```

Where each thing lives:

| Place | What lives there |
| --- | --- |
| **Plan** | Title, description, acceptance checklist, column (state), initiative (the batch), `blocked_by` links, a business-language closing comment, questions for a person. No paths, code or test output. |
| **GitHub PR** | The code, the review, the test evidence (the `LOCAL_CI=...` line in the PR body) and the merge. The title starts with `KEY-N `; `b9-close` uses that prefix to close the task. |
| **Repo** | `.b-pipeline/project.json` (key `plan`: MCP, project key, column ids), `ci.sh`, the feature docs. |
| **Worktree, untracked** | `.b7/` (`lote/<KEY-N>.md` copy of the task for the builder, `pr-body.md`). |

Rules that shape the flow:

- **Only the session writes to Plan, one call at a time.** Subagents never write to Plan. That is why `b7` runs in the session thread.
- **The task is read once.** In a batch, the coordinator copies each task to `.b7/lote/<KEY-N>.md` and the builder reads that file.
- **Isolation by worktree.** Every task is built in its own `git worktree` and branch. The main checkout is never edited.
- **No comments in `src/`.** The why goes in the feature docs.

---

## 2. Prerequisites

| Requirement | Why | Check |
| --- | --- | --- |
| **Claude Code or pi** | The plugin runs in either harness. | `claude --version` / `pi --version` |
| **Plan MCP server** (`plan`) | Tasks are read and closed there. Not needed if you only use GitHub issues. | `claude mcp list` |
| **`gh` CLI, authenticated** | PRs, reviews and merges go through `gh`. | `gh auth status` |
| **A git repo with a GitHub remote** | PRs are opened against `origin`. The default branch is detected. | `gh repo view` |
| **A SvelteKit 3 project** | `b2-build-feature` targets Svelte 5.63+ and SvelteKit 3.7+ only (`remoteFunctions`, `experimental.async`, `tracing.server`). A SvelteKit 2 repo migrates first, as its own task: `npx sv migrate sveltekit-3`. | `pnpm ls @sveltejs/kit svelte` |
| **Playwright in the repo** | Every screen change is tested in a real browser. `scripts/browser-check.sh <repo> --crear` copies the config, the fixtures and `Region.svelte`. | `pnpm exec playwright --version` |
| **A `ci.sh` at the repo root** | Every CI level calls it. See [§8](#8-installation-in-a-repo). | `./ci.sh` |

> No GitHub Actions required. `scripts/local-ci.sh` calls the repo's own `ci.sh` at one of three levels: `cambio` once before each PR, `integracion` once after a batch is merged, `golive` before a version bump or a production deploy.

---

## 3. Installing the plugin

1. **Add the marketplace** (a URL or a local path both work):

   ```bash
   claude plugin marketplace add https://github.com/jporre/sveltekit-verticalslices
   ```

2. **Install the plugin:**

   ```bash
   claude plugin install b-pipeline
   ```

3. **Verify.** Inside Claude Code the skills are namespaced as `b-pipeline:<skill>`. Type `/` and you should see `/b-pipeline:b7-issue-to-pr`.

There is no build step. Claude Code discovers the hooks from `hooks/hooks.json` and the skills from `skills/`. Subagents use the built-in `general-purpose` agent.

### Instalación alternativa: pi

El mismo repo funciona como [paquete pi](https://pi.dev/packages), sin paso extra de empaquetado:

```bash
pi install /ruta/a/b-pipeline-market                              # checkout local
pi install git:github.com/jporre/sveltekit-verticalslices@v4.0.2  # git
```

pi descubre los skills de `skills/` (invocables como `/skill:b7-issue-to-pr CUST-42`) y carga la extensión `pi/b-pipeline-compat.ts`. La extensión usa los mismos scripts de hook que Claude Code (bloqueo de `git worktree add` directo, bloqueo de dumps de `.env`, symlinks de `.env*` a los worktrees) y exporta `CLAUDE_PLUGIN_ROOT` para que los scripts del plugin resuelvan su raíz igual que en Claude Code.

También carga `pi/quick-wins.ts`: `/quickwins` (alias `/qw`, `on`/`off` o alterna) activa un modo por sesión para cambios chicos que no justifican el pipeline. El usuario dicta el cambio cerrado y el agente lo ejecuta sin preguntar ni ampliar alcance, corre solo los tests de lo tocado y reporta breve.

---

## 4. Quick start

```text
/b-pipeline:b7-issue-to-pr CUST-42 resuelve     # one task → merged PR, task closed in Plan
/b-pipeline:b7-issue-to-pr CUST-42              # one task → reviewed PR, left open
/b-pipeline:b10-ship CUST-42 CUST-43 CUST-47    # a batch → merged PRs, one integration check
/b-pipeline:b10-ship --iniciativa=<id>          # every open task of a Plan initiative
```

Words like "resuelve", "termina", "cierra" or "merge" ask `b7` to finish: merge, remove the worktree and close the task. A batch request to `b10` always authorizes finishing.

---

## 5. The skills

Skills are namespaced `b-pipeline:<skill>`.

| Skill | Role |
| --- | --- |
| **b7-issue-to-pr** | One task → one reviewed PR. Reads the task once, moves it to `started`, builds in a worktree following `skills/b7-issue-to-pr/references/carril.md`, runs CI `cambio` and the browser check, opens the PR and runs `b6` once. With "resuelve"/"termina"/"cierra" it hands off to `b9-close`. Creates the `plan` block of `.b-pipeline/project.json` the first time. |
| **b10-ship** | A batch of Plan tasks (an initiative or a `KEY-N` list). The session coordinates: coordinator → implementers → browser check → reviewers. One lane per feature folder (up to 6 in parallel, `general-purpose` subagents), the coordinator runs the browser check of each PR one at a time, one independent reviewer per PR, serial merges, one CI `integracion` run and one integrated browser check, closing in Plan. Also the go-live (section «Salida a producción»). |
| **b1-add-worktree** | Creates an isolated worktree (`setup-worktree.sh`: free dev port, `.env*` links, install) and gates on a clean tree (`assert-clean.sh`). |
| **b2-build-feature** | The SvelteKit build guide: a screen is two files — `+page.svelte` (presentation: runes and isolated regions) and `data.remote.ts` (security and data: guard, zod, SQL, refresh). Never `load`, never form actions: reads are `query`, forms are the remote `form`. Each data block sits in a named `<Region>` so one failure does not take the screen down and every error and remote call can be found in telemetry. `check-slice.sh` rejects old Svelte 4 / SvelteKit 2 syntax; `browser-check.sh` proves the screen in a real browser. |
| **b3-git-commit** | Conventional commits with intelligent staging and a clean-tree gate. The message of a Plan task starts with `KEY-N`. |
| **b4-pull-request** | Creates the PR (`--plan=KEY-N` or `--issue=N`, `--body-file`). |
| **b6-pr-review** | Reviews a PR across five areas and emits `B6_VERDICT ... blockers=N`, with ` human=required` when a person must look. Reads the `LOCAL_CI=...` and `BROWSER_CHECK=...` lines instead of re-running tests; a PR that touches a screen without `BROWSER_CHECK=pass` and `specs` above 0 for its last commit is a blocker. Screens built on `@bnexchile/data-table` also go through `table-rules.sh` (`skills/b6-pr-review/references/table-rules.md`); `TABLE_RULES=fail` blocks approval. Flags `--auto` (called by an orchestrator) and `--light`. |
| **b9-close** | Finishes a PR: commits and pushes anything pending, runs the review if missing, merges with the repo's merge strategy, closes the Plan task (checklist, comment, `completed`) and removes the worktree and branch. |
| **bt1-data-table** | Every screen with a table. Generates columns, remote functions, the database query (PostgreSQL or MongoDB) and the browser test for a screen that uses `@bnexchile/data-table`. The table runs on the server by default; `client` mode needs measured evidence. |
| **qw** | Quick-wins mode for small changes, **user-invoked only**. `/b-pipeline:qw [change]`: execute exactly what was dictated, test only what was touched, short report. |

> The `bN-` prefixes reflect creation order, not execution order. Directories are never renamed.

---

## 6. CI levels

The plugin has no gate list of its own. `scripts/local-ci.sh <repo> <level>` picks the command, calls the repo's `ci.sh`, skips a tree that already passed, and always ends with one line:

```text
LOCAL_CI=pass|fail nivel=<n> tree=<hash|sucio|-> sha=<HEAD> cache=0|1 secs=<s> log=<ruta|-> [motivo=<m>]
```

| Level | Default command | When | Who runs it |
| --- | --- | --- | --- |
| *(editing)* | `pnpm test:unit related --run <files>` | While editing | The builder, by hand |
| **`cambio`** | `./ci.sh` (types, format and lint of the changed files, affected tests; no build) | Once, with everything committed, before the push or the PR | `b7` step 5, each `b10` lane |
| **`integracion`** | `./ci.sh` with `CI_BASE` = the commit before the first merge of the batch | Once per batch, after all PRs are merged | Only the `b10` coordinator |
| **`golive`** | `./ci.sh completo` (all tests and the build) | Before a version bump, a `v*` tag, a production deploy or a release | `b10` «Salida a producción» |

- A repo can rename a level with the keys `ci_cambio`, `ci_integracion` or `ci_golive` in `.b-pipeline/project.json` (for example `"ci_integracion": "./ci.sh despliegue"`).
- `cambio` goes up to `golive` by itself when `version` in `package.json` changed against the base or `HEAD` carries a `v<number>` tag (`motivo=version`).
- A tree that passed a level, or a higher one, is not run again (`cache=1`). A commit that only changes `"version"` inherits the green of its parent. `local-ci.sh . --verde golive` runs nothing and answers whether this tree passed; a repo's image script starts with it.
- `integracion` and `golive` run one at a time per machine (lock). `cambio` caps Vitest at 4 workers.
- Without `ci.sh` the line says `motivo=sin-ci.sh` and exits 2. No gates are invented.
- The PR review never re-runs tests: the evidence is the `LOCAL_CI=...` line in the PR body, with `sha=` equal to the last commit. GitHub checks are not read.

### Browser check

Every change to a `.svelte` file or a `*.remote.ts` file is tested in a real browser before the PR. The test is code: one `<feature>.e2e.ts` next to the screen, run once by one script. Nobody drives the browser step by step with click-and-snapshot tools.

```text
bash scripts/browser-check.sh <repo> [spec ...] [--pr <N>]
BROWSER_CHECK=pass|fail specs=<n> sha=<HEAD> secs=<s> log=<ruta|-> [motivo=<m>]
```

- With no spec it runs the `*.e2e.ts` of each route folder the change touches (the nearest folder upward inside the feature). A touched folder with no test is `motivo=sin-spec`, exit 2. A change to a shared component under `src/lib` runs every test under `src/routes`.
- With uncommitted changes the line says `sha=sucio`; it is not accepted as evidence for a PR.
- In a worktree it starts that worktree's `./dev.sh` on its own port and stops it at the end. A port held by another checkout is `motivo=puerto-ajeno`.
- It shares the machine lock with `local-ci.sh`: one heavy run at a time.
- `--pr <N>` writes the line into the PR body. `--crear` copies `templates/playwright.config.ts`, `templates/e2e/fixtures.ts` and `templates/Region.svelte` into a repo that lacks them.
- `b7` runs it after CI `cambio`. In a `b10` batch the coordinator runs it per PR; lane subagents write the test and do not open a browser.
- The command can be replaced with the key `browser_check` in `.b-pipeline/project.json`.

### One script, one line

A multi-step operation is one script that ends in one machine-readable line. The agent reads that line, and on a failure the last lines the script prints; it does not keep diffs, snapshots or logs in its context.

| Script | Last line |
| --- | --- |
| `scripts/local-ci.sh` | `LOCAL_CI=pass\|fail ...` |
| `scripts/browser-check.sh` | `BROWSER_CHECK=pass\|fail ...` |
| `skills/b2-build-feature/scripts/check-slice.sh` | `SLICE_CHECK ok \| violations=<n>` |
| `skills/b6-pr-review/scripts/verdict.sh` | `B6_VERDICT verdict=... blockers=N warnings=M` |

---

## 7. Closing policy: three classes

One question decides the class: **can I finish this now, with the access of this session, without a person answering or doing something?**

| Class | Criterion | What the agent does |
| --- | --- | --- |
| **1. Done now** | Yes. Includes every small, in-scope, low-risk fix (fits in the same PR, a `git revert` undoes it), and commit, push, PR, review, merge, cleanup and the Plan update when the request was to resolve, finish, close or ship. | Does it in the same change and reports it in one line. No question, no new task, no PR per finding. |
| **2. Real decision** | No, and what is missing is a decision nobody took: scope change, destructive or outward-facing action (production, data, messages to third parties), a business rule with no reversible default. | Asks once, as early as possible, all questions together with a recommendation each. Meanwhile continues with everything else. |
| **3. Goes to Plan** | No, and it cannot be settled in this conversation: depends on a third party, a date, a datum or credential only a person has, a check impossible in this environment. | Moves the task to «Needs info» (or creates one there) with the exact question, who answers, what is done and how to resume. One line in the report. Does not wait. |

A task goes to «Needs info» only when five conditions hold: the block is external; the agent already searched the repo, the task and the data; no reasonable option exists that a `git revert` undoes; everything that does not depend on the answer is done; the question can be written exactly.

`b9-close` does not merge a PR whose review says `blockers>0` or ` human=required`: it leaves the PR open and says why in one line.

---

## 8. Installation in a repo

1. **CI.** If the repo has no `ci.sh`, create it from the template and adjust it to the scripts of `package.json`:

   ```bash
   bash scripts/local-ci.sh <repo> --crear-ci     # copies templates/ci.sh with the repo's package manager
   ```

2. **Browser check.** Once per repo:

   ```bash
   bash scripts/browser-check.sh <repo> --crear   # playwright.config.ts, e2e/fixtures.ts, src/lib/components/Region.svelte
   pnpm add -D @playwright/test && pnpm exec playwright install chromium
   ```

   The repo also needs a development-only login endpoint for the tests (`GET /api/auth/dev/login-as/<email>`, 404 outside `dev`), and `handleError` in `hooks.server.ts` and `hooks.client.ts` (`skills/b2-build-feature/references/regiones-y-telemetria.md`).

3. **Plan.** Run `b7` once on a task of the repo. It writes the `plan` block of `.b-pipeline/project.json` with one `get_project` call (and creates the «Needs info» column if the project lacks it):

   ```json
   "plan": { "mcp": "plan", "key": "CUST",
     "columns": { "backlog": 7, "needs_info": 42, "unstarted": 8, "started": 9, "completed": 10, "canceled": 11 } }
   ```

4. **CLAUDE.md.** Paste this block in the repo's `CLAUDE.md`. Adapt the content of each bullet; do not add bullets. A repo with another layout inside the feature folder (`server/`, `ui/`, `tests/`, `docs/`) changes only «Estructura» and «Comentarios»; a repo without demo scripts deletes «Demo».

   ```markdown
   ## Flujo de trabajo

   - **Tareas.** Viven en Plan, proyecto `CUST` (MCP `plan`). Los ids de columna están en `.b-pipeline/project.json`. Una tarea que espera a una persona va a la columna «Needs info» con un comentario: la pregunta exacta, quién responde, qué quedó hecho y cómo se retoma.
   - **Verificación.** Mientras editas: `pnpm test:unit related --run <archivos>`. `./ci.sh` una vez antes del push. `./ci.sh despliegue` una vez después de fusionar un lote. `./ci.sh completo` solo antes de `pnpm version`.
   - **Estructura.** La carpeta de la ruta es el feature: `+page.svelte` y `data.remote.ts`. PostgreSQL procesa los datos; la página los lee con `$derived(await ...)`. Ningún `*.remote.ts` bajo `src/lib`. `src/lib` es para lo que usan 3 features o más.
   - **Demo.** Los guiones `e2e/guion-*.script.ts` corren solo a pedido, con `--video` y `--reset`. No son parte de `ci.sh`.
   - **Comentarios.** Sin comentarios en `src/`. El porqué va en el `README.md` del feature.
   ```

---

## 9. Hooks

Installing the plugin registers the hooks in `hooks/hooks.json`. Each one has a timeout. All run locally, with no network calls and no telemetry.

| Event | Script | What it does |
| --- | --- | --- |
| `PreToolUse` Bash | `block-git-worktree-add.sh` | Blocks a raw `git worktree add` and points to `b1-add-worktree`. Allows a temporary worktree under `/tmp` without a new branch, and the words inside a heredoc. |
| `PreToolUse` Bash and Read | `block-env-dump.sh` | Blocks dumping or reading a secret-bearing env file (`.env`) and `env` dumps such as `bash -c 'env'`. Allows a `.env` tracked in git, `grep -c`, `sed -i` and output redirected to a file. Cases: `hooks/tests/block-env-dump.test.sh`. |
| `PostToolUse` Bash | `link-worktree-env.sh` | After `setup-worktree.sh`, symlinks the parent repo's untracked `.env*` files into the worktree. Non-fatal and idempotent. |
| `SessionStart` | `write-root-marker.sh` | Writes the plugin path to `~/.claude/b-pipeline.root`, a fallback for `${CLAUDE_PLUGIN_ROOT}` (Codex and reference files). |

`hooks/env-probe.sh` is not a hook. It is the safe way to inspect an env file after a block: it prints a fingerprint per key (`set`, length, hash prefix), never the value.

---

## 10. Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `LOCAL_CI=fail ... motivo=sin-ci.sh` | The repo has no `ci.sh` | `bash scripts/local-ci.sh <repo> --crear-ci`, adjust, commit |
| `LOCAL_CI=fail` with a `sha=` older than the last commit | Commits after the CI run | Run `local-ci.sh <worktree> cambio` again; the PR body must carry the new line |
| `BROWSER_CHECK=fail ... motivo=sin-playwright` | The repo has no Playwright config | `bash scripts/browser-check.sh <repo> --crear`, add `@playwright/test`, commit |
| `BROWSER_CHECK=fail ... motivo=sin-spec` | A touched route folder has no `*.e2e.ts` | Write the test next to the screen (`b2-build-feature/references/prueba-navegador.md`) |
| `b9-close` leaves the PR open | `blockers>0`, ` human=required`, or a conflict | Fix the blockers in the same PR, or look at the case the line names |
| A blocked `git worktree add` | The hook wants `setup-worktree.sh` | `bash skills/b1-add-worktree/scripts/setup-worktree.sh <branch>` |
| An old worktree still has the budget pre-commit hook | Installed by a version before 2.0.0 | Inside that worktree: `git config --worktree --unset core.hooksPath` |

---

## 11. Compatibilidad con @bnexchile/data-table

Las pantallas con tabla usan el paquete `@bnexchile/data-table`, que el skill `bt1-data-table` genera. Esta matriz indica con qué versiones se usa cada plugin.

| Plugin b-pipeline | `@bnexchile/data-table` | Svelte | SvelteKit | zod | Base de datos |
| --- | --- | --- | --- | --- | --- |
| 4.0.x | 1.0.x (candidata `1.0.0-rc.2`) | 5.63 o superior | 3.7 o superior | 4.6 o superior | PostgreSQL 18 con `drizzle-orm`, o MongoDB 8 |
| 3.x | No usa el paquete: las tablas se copian con TanStack | 5.63 o superior | 3.7 o superior | No aplica | No aplica |

La candidata `1.0.0-rc.2` está publicada en GitHub Packages de `bnexchile` desde el 01-01-2027, con la etiqueta `next` (`pnpm add @bnexchile/data-table@next zod`). El paquete es privado: instalarlo pide un token clásico con `read:packages` en `NODE_AUTH_TOKEN`. Cuando salga la 1.0.0, se instala sin etiqueta.

El plugin 4.0.x cambia la forma de construir tablas. `check-slice.sh` rechaza una tabla hecha a mano o copiada. Un repo con tablas propias migra con la [receta de migración](skills/bt1-data-table/references/migracion.md), que incluye los pasos y la reversión de cada etapa.
