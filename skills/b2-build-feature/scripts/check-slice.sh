#!/usr/bin/env bash
# check-slice.sh — valida la conformidad de un cambio contra references/slice-spec.md
# de forma MECÁNICA (lo que el juicio LLM no necesita mirar). Corre sobre el diff.
#
# Uso: bash check-slice.sh [base-ref]
#   En un monorepo, desde la carpeta de la app (la que tiene src/); revisa solo esa app.
#   base-ref  rama/commit base a comparar (default: rama default del repo via
#             bp_default_branch). Compara el working tree contra el merge-base, así cubre tanto cambios
#             ya commiteados en la rama como cambios sin commitear (antes del commit).
#
# Checklist mecánico (slice-spec.md, checklist de conformidad):
#   1. Nada NUEVO bajo src/lib/features/ (tolerancia legacy: EDITAR ahí es OK).
#   2. Ningún *.remote.ts NUEVO bajo src/lib/.
#   3. Ningún .js NUEVO bajo src/routes/ (siempre .ts).
#   4. (WARNING) Archivos NUEVOS en $lib fuera de la tabla de excepciones del spec.
#   5. +page.server.ts / +layout.server.ts NUEVOS (sin load() ni form actions).
#   6. (WARNING) Archivo de types NUEVO en un feature (el tipo es el retorno de la query).
#   7. (WARNING) Líneas agregadas a un *.remote.ts con .filter( / .reduce( / .sort(
#      (SQL-first: references/sql-first.md).
#   8. Sintaxis vieja en líneas AGREGADAS bajo src/ (references/sintaxis-vigente.md):
#      load, actions, use:enhance, $app/forms, $app/stores, $app/environment, $env/,
#      on:evento, export let, $:, <slot>, {@const}, createEventDispatcher,
#      <svelte:component>, <svelte:self>.
#      (WARNING) $lib/, {#await}, $effect( y onMount( agregados, pushState, replaceState,
#      invalidateAll, searchParams en un .svelte (el estado de interfaz es $state).
#   9. (WARNING) +page.svelte / +layout.svelte que lee datos con await sin <Region> ni
#      <svelte:boundary> (references/regiones-y-telemetria.md).
#
# Los checks 7 y 8 miran solo líneas agregadas: editar un archivo antiguo sin sumar
# sintaxis vieja no es violación.
#
# Exit codes estables:
#   0  sin violaciones (puede haber WARNINGs)
#   1  1+ violaciones
#   2  error de uso / entorno
# Última línea: SLICE_CHECK ok | SLICE_CHECK violations=<n>
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "${CLAUDE_PLUGIN_ROOT:-$SCRIPT_DIR/../../..}/scripts/lib.sh"

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "ERROR: no es un repo git" >&2; exit 2; }
# En un monorepo se corre desde la carpeta de la app: ahí está src/ y las rutas son relativas a ella.
[ -d src ] || cd "$REPO_ROOT"

BASE="${1:-}"
if [ -z "$BASE" ]; then
  BASE="$(bp_default_branch 2>/dev/null || true)"
fi
[ -z "$BASE" ] && { echo "ERROR: no se pudo determinar base-ref (probar: check-slice.sh <base>)" >&2; exit 2; }

MB="$(git merge-base "$BASE" HEAD 2>/dev/null)" || { echo "ERROR: base-ref inválido: $BASE" >&2; exit 2; }

# name-status del working tree vs merge-base: A=added, M=modified, D=deleted, R=renamed.
# git diff NO lista archivos untracked (nuevos sin `git add`); los sumamos como A
# para que el check funcione tanto antes del commit (b2) como sobre commits (b6).
CHANGED="$(git -c core.quotePath=false diff --relative --name-status "$MB")"
TAB="$(printf '\t')"
UNTRACKED="$(git -c core.quotePath=false ls-files --others --exclude-standard | sed "s/^/A${TAB}/")"
[ -n "$UNTRACKED" ] && CHANGED="${CHANGED:+$CHANGED
}${UNTRACKED}"

violations=0
warnings=0
viol() { echo "VIOLATION: $*"; violations=$((violations + 1)); }
warn() { echo "WARNING:   $*"; warnings=$((warnings + 1)); }
legado() { # legado <viol|warn> <regex> <mensaje>: cuenta las líneas agregadas que calzan
  local n
  n="$(printf '%s\n' "$added" | grep -cE -- "$2" || true)"
  if [ "${n:-0}" -gt 0 ]; then "$1" "$3 (${n} línea(s) nuevas): $path"; fi
}

while IFS=$'\t' read -r status path rest; do
  [ -z "${status:-}" ] && continue
  # Renombrados (Rxxx) traen 'path' = origen y 'rest' = destino.
  old=""
  case "$status" in
    R*) old="$path"; path="$rest"; status="A" ;;
  esac
  [ -z "${path:-}" ] && continue
  base="$(basename "$path")"

  # Líneas agregadas del archivo (diff contra el merge-base, o el archivo entero si es untracked).
  added=""
  case "$path" in
    src/*.svelte|src/*.ts)
      if [ -f "$path" ]; then
        added="$({ git diff --relative -M "$MB" -- ${old:+"$old"} "$path" | grep -E '^\+[^+]'; git ls-files --error-unmatch "$path" >/dev/null 2>&1 || sed 's/^/+ /' "$path"; } || true)"
      fi ;;
  esac

  # --- Check 7 (WARNING): SQL-first, JavaScript que procesa filas en un remote ---
  case "$path" in
    src/*.remote.ts)
      legado warn '\.(filter|reduce|sort)\(' ".filter/.reduce/.sort en un remote — filtrar, sumar y ordenar va en la consulta (sql-first.md)" ;;
  esac

  # --- Check 8: sintaxis vieja en líneas agregadas (sintaxis-vigente.md) ---
  if [ -n "$added" ]; then
    legado viol '\$app/(forms|stores|environment)|\$env/' "\$app/forms, \$app/stores, \$app/environment o \$env/ — usar el form remoto, \$app/state y \$app/env"
    legado warn '\$lib/' "\$lib/ — usar #lib/... con extensión de archivo"
    legado warn '(^|[^.[:alnum:]_])(pushState|replaceState|invalidateAll)\(' "pushState/replaceState/invalidateAll — usar goto(url, { shallow: true }) y refreshAll()"
    case "$path" in
      src/routes/*.ts)
        legado viol 'export (const|let|async function|function) (load|actions)[^[:alnum:]_]' "load() o form actions — los datos llegan por query y las escrituras por form/command en data.remote.ts" ;;
    esac
    case "$path" in
      *.svelte)
        legado viol 'use:enhance' "use:enhance — usar <form {...f.enhance(...)}> del form remoto"
        legado viol '[[:space:]]on:[a-z]+[|=[:space:]>]' "on:evento — usar onevento={...}"
        legado viol '^\+[[:space:]]*export let ' "export let — usar \$props()"
        legado viol '^\+[[:space:]]*\$:[[:space:]]' "\$: — usar \$derived"
        legado viol '<slot[[:space:]/>]|\$\$slots' "<slot> — usar {@render children()} y snippets"
        legado viol '\{@const ' "{@const} — usar {const x = \$derived(...)}"
        legado viol 'createEventDispatcher|<svelte:(component|self)' "createEventDispatcher, <svelte:component> o <svelte:self> — usar props función y el componente directo"
        legado warn 'searchParams' "searchParams — filtro, pestaña y página son \$state, no se sincronizan con la URL"
        legado warn '\{#await ' "{#await} — para datos remotos, await directo dentro de <Region>"
        legado warn '\$effect\(|onMount\(' "\$effect/onMount agregado — no trae datos ni copia estado; confirmar que es la salida de emergencia" ;;
    esac
  fi

  # --- Check 9 (WARNING): await de datos en la página sin región ---
  case "$base" in
    +page.svelte|+layout.svelte)
      if [ -n "$added" ] && grep -qE 'await [a-z_]+\(' "$path" && ! grep -qE '<Region|<svelte:boundary' "$path"; then
        warn "lee datos con await sin <Region> ni <svelte:boundary> — un error bota la pantalla completa (regiones-y-telemetria.md): $path"
      fi ;;
  esac

  # Solo los cambios que AGREGAN archivos disparan los checks de estructura.
  # (EDITAR un archivo existente = M/D => tolerancia legacy, no es violación.)
  [ "$status" = "A" ] || continue

  # --- Check 2: ningún remote bajo src/lib/ (vive en la carpeta de ruta de su feature) ---
  case "$path" in
    src/lib/*.remote.ts)
      viol "*.remote.ts NUEVO bajo src/lib/ — vive en la carpeta de ruta de su feature: $path"
      continue ;;
  esac

  # --- Check 3: siempre .ts, nunca .js ---
  case "$path" in
    src/routes/*.js) viol "archivo .js NUEVO (siempre .ts): $path" ;;
  esac

  # --- Check 5: sin load() ni form actions ---
  case "$base" in
    +page.server.ts|+layout.server.ts)
      viol "$base NUEVO — sin load() ni form actions: los datos van en data.remote.ts y el guard de página en hooks.server.ts: $path" ;;
  esac

  # --- Check 6 (WARNING): el tipo de la pantalla es el retorno de la query ---
  case "$path" in
    src/routes/*/types.ts|src/routes/*-types.ts)
      warn "archivo de types NUEVO — exportar el tipo desde data.remote.ts (un feature son dos archivos): $path" ;;
  esac

  # --- Check 1: nada nuevo bajo src/lib/features/ ---
  case "$path" in
    src/lib/features/*)
      viol "feature NUEVO bajo src/lib/features/ (prohibido; va colocado en src/routes/): $path"
      continue ;;
  esac

  # --- Check 4 (WARNING): $lib nuevo fuera de la tabla de excepciones ---
  case "$path" in
    src/lib/components/ui/*) : ;;                 # shadcn-svelte
    src/lib/components/Region.svelte) : ;;         # región aislada (plantilla del plugin)
    src/lib/server/db/*|src/lib/server/db.ts) : ;; # conexión/schema DB
    src/lib/*)
      warn "archivo NUEVO en \$lib — justificar como transversal 3+ features o mover al slice: $path" ;;
  esac
done <<< "$CHANGED"

echo ""
if [ "$violations" -eq 0 ]; then
  echo "SLICE_CHECK ok"
  exit 0
fi
echo "SLICE_CHECK violations=${violations}"
exit 1
