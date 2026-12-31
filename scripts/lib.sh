#!/usr/bin/env bash
# lib.sh — contratos inter-skill compartidos del pipeline b (bash 3.2-safe).
# Uso: . "$PLUGIN_ROOT/scripts/lib.sh"   |   bash lib.sh selftest
#
# Cada contrato entre skills vive una vez acá: el copy-paste diverge.
#
# Funciones:
#   bp_find_pr <issue> [open|merged]   PR cuyo body cierra el issue, con frontera
#                                      de dígitos ([^0-9]|$): #261 NO matchea #2610.
#                                      Imprime el número o vacío.
#   bp_b6_verdict <pr>                 delega en b6-pr-review/scripts/verdict.sh read
#                                      (lector único del marker; exit 3 sin marker).
#   bp_default_branch                  rama default del repo (main/master/lo que
#                                      sea): origin/HEAD -> gh -> main|master
#                                      local. NUNCA hardcodear 'master' en un
#                                      script: usar esto. Exit 1 si no resuelve.
#   bp_branch_name <type> <n> <slug>   nombre de feature branch según git config
#                                      b-pipeline.branchPattern (o env
#                                      B_PIPELINE_BRANCH_PATTERN); placeholders
#                                      {type} {issue} {slug}; default
#                                      '{type}/{issue}-{slug}' = comportamiento
#                                      histórico feat/<n>-<slug>.
#   bp_project <clave> [default] [dir]  valor de .b-pipeline/project.json
#                                      (pm, worktree_port_start, base_branch...)
#                                      o el default.
#   bp_ui_files                        filtra de stdin las rutas que exigen prueba en navegador.
#   bp_pm [dir]                        package manager: project.json > campo
#                                      packageManager > lockfile > pnpm.

# Filtra de stdin las rutas que cambian lo que una pantalla muestra o entrega: exigen prueba en
# navegador (browser-check.sh y pr-context.sh).
bp_ui_files() {
  grep -E '(^|/)src/(.*(\.svelte|\.remote\.ts)|routes/(.*/)?((columnas|consulta\.server)\.ts|(export|descarg)[^/]*/\+server\.ts))$' \
    | grep -vE '(^|/)src/routes/(.*/)?api/.*\+server\.ts$'
}

# set estricto solo al ejecutar directo (selftest); al sourcear NO se impone
# set -e/-u al caller (los snippets de SKILL.md corren sin modo estricto).
if [ "${BASH_SOURCE[0]:-}" = "$0" ]; then set -euo pipefail; fi

# Raíz del plugin. zsh-safe: al sourcear desde zsh BASH_SOURCE no existe y el
# fallback por dirname resolvería relativo al cwd — priorizar los env vars que
# todos los snippets de SKILL.md definen antes de sourcear (PLUGIN_ROOT).
_BP_ROOT="${CLAUDE_PLUGIN_ROOT:-${PLUGIN_ROOT:-}}"
[ -n "$_BP_ROOT" ] || _BP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"

bp_find_pr() {
  local n="$1" state="${2:-open}"
  gh pr list --state "$state" --limit 100 --json number,body \
    --jq "[.[] | select(.body | test(\"[Cc]loses #${n}([^0-9]|$)\"))] | (.[0].number // empty)"
}

bp_b6_verdict() {
  bash "$_BP_ROOT/skills/b6-pr-review/scripts/verdict.sh" read "$1"
}

bp_project() {
  local key="$1" def="${2:-}" dir="${3:-}" root f v=""
  root="$(git -C "${dir:-.}" rev-parse --show-toplevel 2>/dev/null || echo "${dir:-.}")"
  f="$root/.b-pipeline/project.json"
  [ -f "$f" ] && v="$(python3 -c 'import json,sys; v=json.load(open(sys.argv[1])).get(sys.argv[2]); print("" if v is None else v)' "$f" "$key" 2>/dev/null)"
  printf '%s\n' "${v:-$def}"
}

bp_pm() {
  local dir="${1:-.}" root pm
  pm="$(bp_project pm "" "$dir")"
  [ -n "$pm" ] && { printf '%s\n' "$pm"; return 0; }
  root="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null || echo "$dir")"
  pm="$(sed -n 's/.*"packageManager"[[:space:]]*:[[:space:]]*"\([a-z]*\)@.*/\1/p' "$root/package.json" 2>/dev/null | head -1)"
  [ -n "$pm" ] && { printf '%s\n' "$pm"; return 0; }
  if [ -f "$root/pnpm-lock.yaml" ]; then echo pnpm
  elif [ -f "$root/bun.lock" ] || [ -f "$root/bun.lockb" ]; then echo bun
  elif [ -f "$root/yarn.lock" ]; then echo yarn
  elif [ -f "$root/package-lock.json" ]; then echo npm
  else echo pnpm; fi
}

bp_default_branch() {
  local b
  b="$(bp_project base_branch)" && [ -n "$b" ] && { printf '%s\n' "$b"; return 0; }
  b="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)" \
    && { printf '%s\n' "${b#origin/}"; return 0; }
  b="$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name 2>/dev/null)" \
    && [ -n "$b" ] && { printf '%s\n' "$b"; return 0; }
  for b in main master; do
    git show-ref -q --verify "refs/heads/$b" && { printf '%s\n' "$b"; return 0; }
  done
  return 1
}

bp_branch_name() {
  local type="$1" issue="$2" slug="$3" pat
  pat="${B_PIPELINE_BRANCH_PATTERN:-$(git config --get b-pipeline.branchPattern 2>/dev/null || true)}"
  [ -n "$pat" ] || pat='{type}/{issue}-{slug}'
  pat="${pat//\{type\}/$type}"
  pat="${pat//\{issue\}/$issue}"
  pat="${pat//\{slug\}/$slug}"
  printf '%s\n' "$pat"
}

# Fixtures de regresión offline.
bp_selftest() {
  local fails=0 out
  [ -f "$_BP_ROOT/skills/b6-pr-review/scripts/verdict.sh" ] \
    || { echo "lib.sh selftest: no encuentro verdict.sh desde $_BP_ROOT" >&2; fails=1; }
  # bp_branch_name: default histórico + pattern custom vía env (puro, sin git config)
  out="$(bp_branch_name feat 42 login-form)"
  [ "$out" = "feat/42-login-form" ] || { echo "lib.sh selftest: branch_name default -> '$out'" >&2; fails=1; }
  out="$(B_PIPELINE_BRANCH_PATTERN='feature/{issue}-{slug}' bp_branch_name fix 7 x)"
  [ "$out" = "feature/7-x" ] || { echo "lib.sh selftest: branch_name pattern -> '$out'" >&2; fails=1; }
  # bp_default_branch: en un repo git debe resolver no-vacio
  out="$(bp_default_branch || true)"
  [ -n "$out" ] || { echo "lib.sh selftest: default_branch vacío en repo git" >&2; fails=1; }
  # project.json gana sobre la detección; sin él, el lockfile
  local t; t="$(mktemp -d)"
  printf '{}' >"$t/package.json"
  : >"$t/bun.lock"
  out="$(bp_pm "$t")"
  [ "$out" = "bun" ] || { echo "lib.sh selftest: detección -> '$out' (esperaba 'bun')" >&2; fails=1; }
  mkdir -p "$t/.b-pipeline"; printf '{"v":1,"pm":"npm"}' >"$t/.b-pipeline/project.json"
  out="$(bp_pm "$t") $(bp_project nada def "$t")"
  [ "$out" = "npm def" ] || { echo "lib.sh selftest: project.json -> '$out' (esperaba 'npm def')" >&2; fails=1; }
  rm -rf "$t"
  [ "$fails" -eq 0 ] || return 1
  echo "BP_LIB=ok"
}

if [ "${BASH_SOURCE[0]:-}" = "$0" ]; then
  case "${1:-}" in
    selftest) bp_selftest ;;
    *) echo "Usage: . lib.sh  |  $0 selftest" >&2; exit 2 ;;
  esac
fi
