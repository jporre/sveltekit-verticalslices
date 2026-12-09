#!/usr/bin/env bash
# local-ci.sh — corre un nivel de CI del repo y deja una línea legible por máquina.
# El plugin no tiene lista de compuertas propia: delega en el ci.sh del repo (bash 3.2).
#
# Uso:  local-ci.sh [dir] [cambio|integracion|golive]   corre el nivel (por defecto: cambio)
#       local-ci.sh [dir] --verde <nivel>                 no corre nada; exit 0 si este árbol ya pasó ese nivel o uno mayor
#       local-ci.sh [dir] --crear-ci                      crea ci.sh desde templates/ci.sh si el repo no lo tiene
#
# Nivel y comando por defecto (cada uno se puede cambiar con una clave de .b-pipeline/project.json):
#   cambio       ./ci.sh            clave ci_cambio        base: CI_BASE, o la rama por defecto del repo
#   integracion  ./ci.sh            clave ci_integracion   exige CI_BASE = commit previo al lote
#   golive       ./ci.sh completo   clave ci_golive
#
# Reglas:
#   - La base viaja al ci.sh del repo en CI_BASE. Si no existe en el clon, CI_BASE no se exporta
#     y el ci.sh del repo decide (la plantilla revisa el repo completo).
#   - Go-live se detecta solo: si "version" de package.json cambió contra la base, o HEAD lleva una
#     etiqueta v<número>, el nivel «cambio» sube a «golive» (motivo=version).
#   - Un árbol que ya pasó un nivel, o uno mayor, no se vuelve a correr (cache=1). Un commit que solo
#     cambia la línea "version" de package.json hereda el verde de su padre.
#   - integracion y golive corren de a uno por máquina (candado). cambio limita vitest a 4 procesos.
#   - Sin ci.sh en el repo: motivo=sin-ci.sh, exit 2. No se inventan compuertas.
#
# Última línea, siempre:
#   LOCAL_CI=pass|fail nivel=<n> tree=<hash|sucio|-> sha=<HEAD|sin-commits|-> cache=0|1 secs=<s> log=<ruta|-> [motivo=<m>]
# Exit: 0 pass · 1 fail · 2 uso o preparación (motivo dice cuál).
set -uo pipefail
PLUGIN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$PLUGIN/scripts/lib.sh"

dir=.; nivel=cambio; modo=correr; tree=-; sha=-
# linea <pass|fail> <cache> <secs> <log> [motivo]
linea() { echo "LOCAL_CI=$1 nivel=$nivel tree=$tree sha=$sha cache=$2 secs=$3 log=$4${5:+ motivo=$5}"; }

for a in "$@"; do
  case "$a" in
    cambio | integracion | golive) nivel="$a" ;;
    --verde) modo=verde ;;
    --crear-ci) modo=crear ;;
    -*) linea fail 0 0 - argumento-desconocido; exit 2 ;;
    *) dir="$a" ;;
  esac
done
cd "$dir" 2>/dev/null && root="$(git rev-parse --show-toplevel 2>/dev/null)" && cd "$root" \
  || { linea fail 0 0 - no-es-repo-git; exit 2; }

if [ "$modo" = crear ]; then
  [ -f ci.sh ] && { echo "CI_CREADO=ya-existe"; exit 0; }
  pm="$(bp_pm .)"
  sed "s/^PM=pnpm\$/PM=$pm/" "$PLUGIN/templates/ci.sh" >ci.sh && chmod +x ci.sh || exit 1
  echo "CI_CREADO=ci.sh pm=$pm"
  exit 0
fi

sha="$(git rev-parse --short HEAD 2>/dev/null)" || sha=sin-commits
registro="$(cd "$(git rev-parse --git-common-dir)" && pwd)/b-pipeline-ci-verde"
tree=sucio
[ "$sha" != sin-commits ] && [ -z "$(git status --porcelain)" ] && tree="$(git rev-parse 'HEAD^{tree}')"

existe() { git rev-parse -q --verify "$1^{commit}" >/dev/null 2>&1; }
rango() { case "$1" in cambio) echo 1 ;; integracion) echo 2 ;; golive) echo 3 ;; *) echo 0 ;; esac; }

# ¿El árbol $1 pasó el nivel $2 o uno mayor?
arbol_verde() {
  local t n
  [ -f "$registro" ] || return 1
  while read -r t n _; do
    [ "$t" = "$1" ] && [ "$(rango "$n")" -ge "$(rango "$2")" ] && return 0
  done <"$registro"
  return 1
}

# ¿HEAD solo cambia la línea "version" de package.json respecto de su padre?
solo_bump() {
  [ "$(git diff --name-only HEAD~1 HEAD 2>/dev/null)" = package.json ] || return 1
  ! git diff -U0 HEAD~1 HEAD -- package.json | grep -E '^[+-]' | grep -vE '^(\+\+\+|---) ' \
    | grep -vqE '^[+-][[:space:]]*"version"[[:space:]]*:'
}

ya_verde() {
  [ "$tree" != sucio ] || return 1
  arbol_verde "$tree" "$1" && return 0
  solo_bump && arbol_verde "$(git rev-parse 'HEAD~1^{tree}')" "$1"
}

version_de() {
  git show "$1:package.json" 2>/dev/null | python3 -c 'import json,sys
try: print(json.load(sys.stdin).get("version",""))
except Exception: print("")'
}

# Base: CI_BASE si viene; si no, origin/<rama por defecto>, o la rama local en un repo sin remoto.
# La rama por defecto se resuelve sin red: gh queda anulado dentro de la subshell.
base=""
if [ -n "${CI_BASE:-}" ]; then
  existe "$CI_BASE" || { linea fail 0 0 - CI_BASE-no-existe; exit 2; }
  base="$CI_BASE"
else
  rama="$(gh() { return 1; }; bp_default_branch 2>/dev/null || true)"
  if [ -n "$rama" ]; then
    if existe "origin/$rama"; then base="origin/$rama"; elif existe "$rama"; then base="$rama"; fi
  fi
fi

es_golive() {
  [ "$sha" != sin-commits ] || return 1
  git tag --points-at HEAD | grep -qE '^v[0-9]' && return 0
  local comun antes ahora
  [ -n "$base" ] && comun="$(git merge-base HEAD "$base" 2>/dev/null)" || return 1
  antes="$(version_de "$comun")"; ahora="$(version_de HEAD)"
  [ -n "$antes" ] && [ -n "$ahora" ] && [ "$antes" != "$ahora" ]
}

motivo=""
if [ "$nivel" = cambio ] && es_golive; then nivel=golive; motivo=version; fi

if ya_verde "$nivel"; then linea pass 1 0 - "$motivo"; exit 0; fi
if [ "$modo" = verde ]; then linea fail 0 0 - sin-verde; exit 1; fi

case "$nivel" in
  cambio) cmd="$(bp_project ci_cambio)" ;;
  integracion) cmd="$(bp_project ci_integracion)" ;;
  golive) cmd="$(bp_project ci_golive)" ;;
esac
if [ -z "$cmd" ]; then
  [ -f ci.sh ] || { linea fail 0 0 - sin-ci.sh; exit 2; }
  if [ -x ci.sh ]; then cmd="./ci.sh"; else cmd="bash ./ci.sh"; fi
  [ "$nivel" = golive ] && cmd="$cmd completo"
fi
if [ "$nivel" = integracion ] && [ -z "${CI_BASE:-}" ]; then linea fail 0 0 - falta-CI_BASE; exit 2; fi

# Una verificación pesada a la vez por máquina. Un candado sin dueño vivo se descarta.
candado="${LOCAL_CI_LOCK:-/tmp/b-pipeline-ci.lock}"
if [ "$nivel" != cambio ]; then
  until mkdir "$candado" 2>/dev/null; do
    pid="$(cat "$candado/pid" 2>/dev/null || true)"
    if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null; then rm -rf "$candado"; continue; fi
    if [ -z "$pid" ] && [ -n "$(find "$candado" -maxdepth 0 -mmin +1 2>/dev/null)" ]; then rm -rf "$candado"; continue; fi
    sleep 2
  done
  echo $$ >"$candado/pid"
  trap 'rm -rf "$candado"' EXIT
fi

log="/tmp/local-ci-$nivel-$sha-$$.log"
t0=$(date +%s)
if [ -n "$base" ]; then export CI_BASE="$base"; else unset CI_BASE; fi
[ "$nivel" = cambio ] && export VITEST_MAX_WORKERS="${VITEST_MAX_WORKERS:-4}"
if bash -c "$cmd" >"$log" 2>&1; then st=pass; else st=fail; fi
secs=$(($(date +%s) - t0))

if [ "$st" = pass ] && [ "$tree" != sucio ] && [ -z "$(git status --porcelain)" ] \
  && [ "$tree" = "$(git rev-parse 'HEAD^{tree}')" ]; then
  echo "$tree $nivel $(date -u +%Y-%m-%dT%H:%M:%SZ)" >>"$registro"
  tail -n 200 "$registro" >"$registro.tmp" && mv "$registro.tmp" "$registro"
fi
[ "$st" = fail ] && tail -n 40 "$log"
linea "$st" 0 "$secs" "$log" "$motivo"
[ "$st" = pass ]
