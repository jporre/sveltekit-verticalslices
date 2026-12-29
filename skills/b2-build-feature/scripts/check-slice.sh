#!/usr/bin/env bash
# check-slice.sh — valida la conformidad de un cambio contra references/slice-spec.md
# de forma MECÁNICA (lo que el juicio LLM no necesita mirar). Corre sobre el diff.
#
# Uso: bash check-slice.sh [base-ref]
#   base-ref  rama/commit base a comparar (default: rama default del repo via
#             bp_default_branch). Compara el working tree contra el merge-base, así cubre tanto cambios
#             ya commiteados en la rama como cambios sin commitear (antes del commit).
#
# Checklist mecánico (slice-spec.md, checklist de conformidad):
#   1. Nada NUEVO bajo src/lib/features/ (tolerancia legacy: EDITAR ahí es OK).
#   2. Ningún *.remote.ts bajo src/lib/server/.
#   3. Ningún .js NUEVO bajo src/routes/ (siempre .ts).
#   4. (WARNING) Archivos NUEVOS en $lib fuera de la tabla de excepciones del spec.
#   5. (WARNING) +page.server.ts / +layout.server.ts / +page.ts NUEVOS (sin load() para datos).
#   6. (WARNING) Archivo de types NUEVO en un feature (el tipo es el retorno de la query).
#   7. (WARNING) Líneas agregadas a un *.remote.ts con .filter( / .reduce( / .sort(
#      (SQL-first: references/sql-first.md).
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
cd "$REPO_ROOT"

BASE="${1:-}"
if [ -z "$BASE" ]; then
  BASE="$(bp_default_branch 2>/dev/null || true)"
fi
[ -z "$BASE" ] && { echo "ERROR: no se pudo determinar base-ref (probar: check-slice.sh <base>)" >&2; exit 2; }

MB="$(git merge-base "$BASE" HEAD 2>/dev/null)" || { echo "ERROR: base-ref inválido: $BASE" >&2; exit 2; }

# name-status del working tree vs merge-base: A=added, M=modified, D=deleted, R=renamed.
# git diff NO lista archivos untracked (nuevos sin `git add`); los sumamos como A
# para que el check funcione tanto antes del commit (b2) como sobre commits (b6).
CHANGED="$(git diff --name-status "$MB")"
TAB="$(printf '\t')"
UNTRACKED="$(git ls-files --others --exclude-standard | sed "s/^/A${TAB}/")"
[ -n "$UNTRACKED" ] && CHANGED="${CHANGED:+$CHANGED
}${UNTRACKED}"

violations=0
warnings=0
viol() { echo "VIOLATION: $*"; violations=$((violations + 1)); }
warn() { echo "WARNING:   $*"; warnings=$((warnings + 1)); }

while IFS=$'\t' read -r status path rest; do
  [ -z "${status:-}" ] && continue
  # Renombrados (Rxxx) traen 'path' = origen y 'rest' = destino.
  old=""
  case "$status" in
    R*) old="$path"; path="$rest"; status="A" ;;
  esac
  [ -z "${path:-}" ] && continue
  base="$(basename "$path")"

  # --- Check 2: ningún remote bajo src/lib/server/ (el cliente lo importa) ---
  case "$path" in
    src/lib/server/*.remote.ts|src/lib/server/**/*.remote.ts)
      viol "*.remote.ts no puede vivir bajo src/lib/server/ (el cliente lo importa): $path" ;;
  esac

  # --- Check 7 (WARNING): SQL-first, JavaScript que procesa filas en un remote ---
  case "$path" in
    src/*.remote.ts)
      if [ -f "$path" ]; then
        js="$({ git diff -M "$MB" -- ${old:+"$old"} "$path"; git ls-files --error-unmatch "$path" >/dev/null 2>&1 || sed 's/^/+ /' "$path"; } \
          | grep -cE '^\+[^+].*\.(filter|reduce|sort)\(' || true)"
        if [ "${js:-0}" -gt 0 ]; then
          warn "${js} línea(s) nuevas con .filter/.reduce/.sort en un remote — filtrar, sumar y ordenar va en la consulta (sql-first.md): $path"
        fi
      fi ;;
  esac

  # Solo los cambios que AGREGAN archivos disparan los checks de estructura.
  # (EDITAR un archivo existente = M/D => tolerancia legacy, no es violación.)
  [ "$status" = "A" ] || continue

  # --- Check 3: siempre .ts, nunca .js ---
  case "$path" in
    src/routes/*.js) viol "archivo .js NUEVO (siempre .ts): $path" ;;
  esac

  # --- Check 5 (WARNING): sin load() para datos ---
  case "$base" in
    +page.server.ts|+layout.server.ts|+page.ts)
      warn "$base NUEVO — los datos llegan por remote functions, no por load(): $path" ;;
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
