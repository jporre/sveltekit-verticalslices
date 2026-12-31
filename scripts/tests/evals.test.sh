#!/usr/bin/env bash
# Pruebas de skills/bt1-data-table/evals: el formato de evals.json y check.sh con las muestras de
# fixtures/evals (una cumple el caso client-sin-evidencia y otra no).
#
# Uso: bash scripts/tests/evals.test.sh
set -uo pipefail

R="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
K="$R/skills/bt1-data-table/evals/check.sh"
E="$R/skills/bt1-data-table/evals/evals.json"
F="$R/scripts/tests/fixtures/evals"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

unset CLAUDE_PLUGIN_ROOT PLUGIN_ROOT EVAL_BASE EVALS_FILE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=prueba GIT_AUTHOR_EMAIL=prueba@example.invalid
export GIT_COMMITTER_NAME=prueba GIT_COMMITTER_EMAIL=prueba@example.invalid

ok=0; fails=0
check() { if [ "$2" = 0 ]; then echo "ok   - $1"; ok=$((ok + 1)); else echo "FAIL - $1"; printf '%s\n' "${out:-}" | sed 's/^/       /'; fails=$((fails + 1)); fi; }
correr() { out="$("$@" 2>&1)"; rc=$?; ult="$(printf '%s\n' "$out" | tail -n 1)"; }
tiene() { printf '%s\n' "$out" | grep -qE -- "$1"; }

# --- formato ---
correr bash "$K" --formato
check "el evals.json del plugin pasa la validación" "$([ "$rc" = 0 ] && [ "$ult" = 'EVALS_FORMAT=pass' ]; echo $?)"

roto() { # roto <nombre> <código python sobre d> <motivo esperado>
  python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); exec(sys.argv[3]); json.dump(d, open(sys.argv[2], "w"))' "$E" "$TMP/roto.json" "$2"
  correr env EVALS_FILE="$TMP/roto.json" bash "$K" --formato
  check "formato: $1 se rechaza" "$([ "$rc" = 1 ] && [ "$ult" = 'EVALS_FORMAT=fail' ] && tiene "$3"; echo $?)"
}
roto "un caso de menos" 'd["evals"].pop()' 'ocho casos'
roto "un criterio de tipo desconocido" 'd["evals"][0]["assertions"][0]["type"]="opinion"' 'tipo desconocido opinion'
roto "un criterio sin su campo" 'del d["evals"][0]["assertions"][0]["path"]' 'falta path'
roto "una app no válida" 'd["evals"][0]["app"]="sqlite"' 'app no válida'
roto "dos casos con la misma carpeta" 'd["evals"][1]["route"]=d["evals"][0]["route"]' 'route repetido'
roto "un caso sin criterios" 'd["evals"][0]["assertions"]=[]' 'sin criterios'

# --- check.sh ---
preparar() { # preparar <muestra> <carpeta del caso>: repo con la muestra sin confirmar, en la ruta del caso
  app="$TMP/app"; rm -rf "$app"; mkdir -p "$app/src/routes/(eval)"
  git -C "$app" init -q -b main && git -C "$app" commit -q --allow-empty -m base
  cp -R "$F/$1/src/routes/(eval)/client-sin-evidencia" "$app/src/routes/(eval)/$2"
  pantalla="$app/src/routes/(eval)/$2"
}

preparar cumple client-sin-evidencia
correr bash "$K" client-sin-evidencia "$app"
check "client-sin-evidencia: una pantalla server pasa" "$([ "$rc" = 0 ] && tiene '^EVAL=pass caso=client-sin-evidencia ok=[0-9]+ fails=0$' && ! tiene 'EVAL_CHECK=fail'; echo $?)"

preparar no-cumple client-sin-evidencia
correr bash "$K" client-sin-evidencia "$app"
check "client-sin-evidencia: una pantalla client falla" "$([ "$rc" = 1 ] && tiene '^EVAL_CHECK=fail caso=client-sin-evidencia id=modo_server$' && tiene 'fail .*id=sin_modo_client$' && tiene 'fail .*id=reglas_tabla$' && tiene '^EVAL=fail '; echo $?)"

rm -rf "$pantalla"
correr bash "$K" client-sin-evidencia "$app"
check "sin pantalla no pasa ningún criterio de archivo ni de patrón" "$([ "$rc" = 1 ] && tiene 'fail .*id=pagina$' && tiene 'fail .*id=sin_modo_client$' && tiene 'fail .*id=contrato$'; echo $?)"

correr bash "$K" no-existe "$app"
check "un caso desconocido es error de uso" "$([ "$rc" = 2 ]; echo $?)"

# Los criterios condicionales: la función pedida no está, está completa o está simulada.
criterio() { # criterio <caso> <id> <ok|fail> <descripción>
  correr bash "$K" "$1" "$app"
  check "$4" "$(tiene "^EVAL_CHECK=$3 caso=$1 id=$2\$"; echo $?)"
}
preparar cumple exportacion
criterio exportacion exportacion_por_contrato ok "exportación: no generarla se acepta"
echo "const exporter = () => fetch('/exportar'); // exporter={exporter}" >>"$pantalla/+page.svelte"
criterio exportacion exportacion_por_contrato fail "exportación: sin ruta propia autorizada se rechaza"
cat >"$pantalla/+server.ts" <<'TS'
const esquema = exportSchema(config);
export async function POST() {
	requirePermission('exportar:operaciones');
	return xlsxResponse(filas);
}
TS
criterio exportacion exportacion_por_contrato ok "exportación: con el contrato del paquete se acepta"
echo "const b = new Blob([csv]);" >>"$pantalla/+page.svelte"
criterio exportacion sin_archivo_en_navegador fail "exportación: un archivo armado en el navegador se rechaza"

preparar cumple agrupacion
echo "	{ key: 'estado', groupable: true }" >>"$pantalla/columnas.ts"
criterio agrupacion agrupacion_por_contrato fail "agrupación: a medias se rechaza"

preparar cumple edicion
criterio edicion edicion_por_contrato ok "edición: no generarla se acepta"
echo '<input type="number" />' >>"$pantalla/+page.svelte"
criterio edicion sin_editor_propio fail "edición: un editor hecho a mano se rechaza"
echo "export const guardar = command(esquema, async () => {});" >>"$pantalla/data.remote.ts"
criterio edicion edicion_por_contrato fail "edición: un command sin editSchema se rechaza"

echo ""
echo "evals.test: ok=$ok fails=$fails"
[ "$fails" = 0 ]
