#!/usr/bin/env bash
# pr-context.sh — Recolecta todo el contexto de un PR para revisión
# Uso: bash pr-context.sh <PR_NUMBER> [--light]
#   --light: fuerza modo light (modo efectivo = flag O size-gate)
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../../../scripts/lib.sh"

PR="${1:?Uso: pr-context.sh <PR_NUMBER> [--light]}"
case "$PR" in -h|--help) echo "Uso: pr-context.sh <PR_NUMBER> [--light]"; exit 0 ;; esac
FORCE_LIGHT=0
[ "${2:-}" = "--light" ] && FORCE_LIGHT=1

# Meta una sola vez: sirve para PR_META y para el size-gate (adds+dels/files).
META=$(gh pr view "$PR" --json number,title,body,author,state,baseRefName,headRefName,additions,deletions,changedFiles,headRefOid,createdAt,url)
ADD=$(echo "$META" | jq -r '.additions // 0')
DEL=$(echo "$META" | jq -r '.deletions // 0')
NFILES=$(echo "$META" | jq -r '.changedFiles // 0')

# Size-gate: light si el PR es chico (adds+dels<300 && files<5), sino full.
# Modo efectivo = flag --light O gate.
MODE=full
if [ "$FORCE_LIGHT" = 1 ] || { [ $((ADD + DEL)) -lt 300 ] && [ "$NFILES" -lt 5 ]; }; then
  MODE=light
fi

# Lista de archivos y diff completo: una sola llamada a cada modo del comando (2 en total).
FILES=$(gh pr diff "$PR" --name-only)
DIFF=$(gh pr diff "$PR")

echo "=== REVIEW_MODE ==="
echo "$MODE"

echo ""
echo "=== PR_META ==="
echo "$META"

echo ""
echo "=== PR_FILES ==="
echo "$FILES"

# En light el size-gate ya acota el PR; el stat per-archivo es redundante.
if [ "$MODE" != light ]; then
  echo ""
  echo "=== PR_DIFF_STAT ==="
  echo "$DIFF" | git apply --stat 2>/dev/null || echo "(stat no disponible)"
fi

echo ""
echo "=== PR_COMMITS ==="
gh pr view "$PR" --json commits --jq '.commits[] | "\(.oid[0:7]) \(.messageHeadline)"'

echo ""
echo "=== PR_DIFF ==="
echo "$DIFF"

echo ""
echo "=== PR_CHECKS ==="
echo "HEAD_SHA=$(echo "$META" | jq -r '.headRefOid')"
HEAD_OID="$(echo "$META" | jq -r '.headRefOid')"
echo "$META" | jq -r '.body // ""' | grep -o 'LOCAL_CI=.*' | tail -1 | grep . || echo "(sin línea LOCAL_CI)"
BC="$(echo "$META" | jq -r '.body // ""' | grep -o 'BROWSER_CHECK=.*' | tail -1 || true)"
echo "${BC:-(sin línea BROWSER_CHECK)}"
# Prueba en navegador: obligatoria cuando el PR toca una pantalla, sus datos o su exportación.
TOCA_UI=false
if [ -n "$(printf '%s\n' "$FILES" | bp_ui_files || true)" ]; then TOCA_UI=true; fi
BC_SHA="$(printf '%s' "$BC" | sed -n 's/.* sha=\([0-9a-f]*\).*/\1/p')"
BC_OK=false
# specs=0 es cero pruebas ejecutadas: no acredita aunque la línea diga pass.
case "$BC" in
  "BROWSER_CHECK=pass specs="[1-9]*) if [ -n "$BC_SHA" ]; then case "$HEAD_OID" in "$BC_SHA"*) BC_OK=true ;; esac; fi ;;
esac
echo "TOCA_UI=$TOCA_UI BROWSER_OK=$BC_OK"

echo ""
echo "=== CLASSIFY_FILES ==="
# Clasifica archivos cambiados por tipo para guiar la revisión
echo "$FILES" | while read -r f; do
  [ -z "$f" ] && continue
  case "$f" in
    *+page.server.ts)      echo "LOAD_SERVER: $f" ;;
    *+page.ts)             echo "LOAD_UNIVERSAL: $f" ;;
    *+layout.server.ts)    echo "LAYOUT_SERVER: $f" ;;
    *+layout.ts)           echo "LAYOUT_UNIVERSAL: $f" ;;
    *+server.ts)           echo "API_ENDPOINT: $f" ;;
    *.remote.ts)           echo "REMOTE_FUNCTION: $f" ;;
    *.server.ts)           echo "SERVER_ONLY: $f" ;;
    *.svelte)              echo "SVELTE_COMPONENT: $f" ;;
    *schemas.ts|*schema.ts) echo "SCHEMA: $f" ;;
    *.ts)                  echo "TYPESCRIPT: $f" ;;
    *.css)                 echo "STYLE: $f" ;;
    *.md)                  echo "DOCS: $f" ;;
    *)                     echo "OTHER: $f" ;;
  esac
done

echo ""
echo "=== FIX_REGRESSION_GATE ==="
# Gate de regresión: un PR fix/* debe tocar un test. Si headRef es fix/* y ningún
# archivo cambiado matchea \.(test|spec|e2e)\. -> FIX_WITHOUT_TEST=true. B6 Area 2 emite
# WARNING pidiendo el test o una justificación explícita.
HEAD_REF=$(echo "$META" | jq -r '.headRefName // ""')
if printf '%s\n' "$HEAD_REF" | grep -qE '^fix/' && ! printf '%s\n' "$FILES" | grep -qE '\.(test|spec|e2e)\.'; then
  echo "FIX_WITHOUT_TEST=true"
else
  echo "FIX_WITHOUT_TEST=false"
fi

echo ""
echo "=== GATE_FINDINGS ==="
# Findings mecánicos ya formateados: b6 los copia tal cual al reporte.
GF=0
if printf '%s\n' "$HEAD_REF" | grep -qE '^fix/' && ! printf '%s\n' "$FILES" | grep -qE '\.(test|spec|e2e)\.'; then
  echo "- **WARNING**: #$PR fix sin test de regresión — agregar un test que falle sin el fix, o justificar por qué no aplica"; GF=1
fi
if [ "$TOCA_UI" = true ] && [ "$BC_OK" = false ]; then
  echo "- **BLOCKER**: #$PR toca pantallas, sus datos o su exportación y no trae BROWSER_CHECK=pass con specs mayor que 0 de su último commit — correr scripts/browser-check.sh <worktree> --pr $PR"; GF=1
fi
# Reglas de tabla sobre el contenido del último commit del PR, no sobre el checkout local.
if printf '%s\n' "$FILES" | grep -qE '\.(svelte|ts)$'; then
  ARBOL="$(mktemp -d)"
  RAIZ="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
  { git -C "$RAIZ" cat-file -e "$HEAD_OID^{commit}" || git -C "$RAIZ" fetch -q origin "pull/$PR/head"; } >/dev/null 2>&1 || true
  if git -C "$RAIZ" archive "$HEAD_OID" 2>/dev/null | tar -x -C "$ARBOL" 2>/dev/null; then
    TR="$(printf '%s\n' "$FILES" | bash "$(dirname "${BASH_SOURCE[0]}")/table-rules.sh" "$ARBOL" - || true)"
    printf '%s\n' "$TR" | sed -n "s/^TABLE_RULE=\([^ ]*\) file=\(.*\) line=\([0-9]*\)$/- **BLOCKER**: \2:\3 regla \1 (references\/table-rules.md)/p"
    printf '%s\n' "$TR" | tail -n 1
    case "$TR" in *TABLE_RULES=fail*) GF=1 ;; esac
  else
    echo "- **BLOCKER**: #$PR reglas de tabla sin correr: el commit $HEAD_OID no está en el repo local — git fetch origin pull/$PR/head"; GF=1
  fi
  rm -rf "$ARBOL"
fi
[ "$GF" = 0 ] && echo "(ninguno)"

echo ""
echo "=== CHANGED_SYMBOLS ==="
# Símbolos exportados tocados por el diff (best-effort, JS/TS). Reusa $DIFF.
# NEW = agregado sin versión eliminada; MODIFIED = firma tocada (línea +/-) o
# cuerpo tocado (contexto del hunk header — cubre modificaciones body-only);
# REMOVED = eliminado sin versión agregada (el caso más destructivo para callers).
EXPORT_RE='export[[:space:]]+(async[[:space:]]+)?(function|const)[[:space:]]+[A-Za-z_$][A-Za-z0-9_$]*'
HUNK_RE='(function|const)[[:space:]]+[A-Za-z_$][A-Za-z0-9_$]*'
sym_names() { # $1: regex; stdin: líneas; stdout: nombres de símbolo únicos ordenados
  grep -Eo "$1" | sed -E 's/.*(function|const)[[:space:]]+//' | sort -u
}
ADDED=$(echo "$DIFF" | grep -E '^\+' | sym_names "$EXPORT_RE" || true)
REMOVED=$(echo "$DIFF" | grep -E '^[-]' | sym_names "$EXPORT_RE" || true)
HUNK_CTX=$(echo "$DIFF" | grep -E '^@@ ' | sed -E 's/^@@[^@]*@@ ?//' | sym_names "$HUNK_RE" || true)
NEW=$(comm -23 <(echo "$ADDED") <(echo "$REMOVED") | grep -v '^$' || true)
SIG_MOD=$(comm -12 <(echo "$ADDED") <(echo "$REMOVED") | grep -v '^$' || true)
GONE=$(comm -13 <(echo "$ADDED") <(echo "$REMOVED") | grep -v '^$' || true)
MODIFIED=$(printf '%s\n%s\n' "$SIG_MOD" "$HUNK_CTX" | sort -u | comm -23 - <(echo "$NEW") | grep -v '^$' || true)
if [ -n "$NEW" ]; then echo "$NEW" | sed 's/^/NEW: /'; fi
if [ -n "$MODIFIED" ]; then echo "$MODIFIED" | sed 's/^/MODIFIED: /'; fi
if [ -n "$GONE" ]; then echo "$GONE" | sed 's/^/REMOVED: /'; fi
if [ -z "$NEW$MODIFIED$GONE" ]; then echo "(sin simbolos exportados detectados)"; fi

