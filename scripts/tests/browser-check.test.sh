#!/usr/bin/env bash
# Pruebas de scripts/browser-check.sh con un repo de juguete bajo un directorio temporal.
# El comando de navegador es un doble (clave browser_check) que anota los specs que recibió.
#
# Uso: bash scripts/tests/browser-check.test.sh
set -uo pipefail

B="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/browser-check.sh"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

unset CI_BASE E2E_ORIGIN CLAUDE_PLUGIN_ROOT PLUGIN_ROOT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=prueba GIT_AUTHOR_EMAIL=prueba@example.invalid
export GIT_COMMITTER_NAME=prueba GIT_COMMITTER_EMAIL=prueba@example.invalid
export BC_LOG="$TMP/bc.log" BC_ROJO="$TMP/rojo" LOCAL_CI_LOCK="$TMP/candado"

ok=0; fails=0
check() { if [ "$2" = 0 ]; then echo "ok   - $1"; ok=$((ok + 1)); else echo "FAIL - $1"; echo "       rc=${rc:-} ult=${ult:-}"; fails=$((fails + 1)); fi; }
correr() { out="$("$@" 2>&1)"; rc=$?; ult="$(printf '%s\n' "$out" | tail -n 1)"; }
es() { printf '%s\n' "$ult" | grep -qE "$1"; }
commit() { git -C "$1" add -A && git -C "$1" commit -q -m "$2"; }

r="$TMP/repo"
git init -q -b main "$r"
mkdir -p "$r/.b-pipeline" "$r/src/routes/pedidos/[id]" "$r/src/routes/clientes" "$r/src/lib"
cat >"$r/doble.sh" <<'DOBLE'
#!/usr/bin/env bash
echo "specs=$*" >>"$BC_LOG"
if [ -f "$BC_ROJO" ]; then echo "ERROR-DE-JUGUETE"; exit 1; fi
DOBLE
chmod +x "$r/doble.sh"
printf '{ "browser_check": "./doble.sh" }\n' >"$r/.b-pipeline/project.json"
printf '{ "name": "juguete" }\n' >"$r/package.json"
echo a >"$r/src/routes/pedidos/+page.svelte"
echo a >"$r/src/routes/pedidos/data.remote.ts"
echo a >"$r/src/routes/pedidos/pedidos.e2e.ts"
echo a >"$r/src/routes/pedidos/[id]/+page.svelte"
echo a >"$r/src/routes/clientes/+page.svelte"
echo a >"$r/src/lib/util.ts"
commit "$r" base
git -C "$r" checkout -q -b feat/x

correr bash "$B" "$r"
check "sin cambios de interfaz: pass sin-interfaz" "$([ "$rc" = 0 ] && es '^BROWSER_CHECK=pass specs=0 .*motivo=sin-interfaz$'; echo $?)"

echo b >"$r/src/lib/util.ts"; commit "$r" util
correr bash "$B" "$r"
check "cambio solo en .ts: sin-interfaz" "$([ "$rc" = 0 ] && es 'motivo=sin-interfaz$'; echo $?)"

echo b >"$r/src/routes/pedidos/[id]/+page.svelte"; commit "$r" detalle
correr bash "$B" "$r"
check "sub-ruta usa la prueba de su feature" "$([ "$rc" = 0 ] && es '^BROWSER_CHECK=pass specs=1 sha=[0-9a-f]+ secs=[0-9]+ log=/' && grep -q 'specs=src/routes/pedidos/pedidos.e2e.ts$' "$BC_LOG"; echo $?)"

echo c >"$r/src/routes/pedidos/data.remote.ts"
correr bash "$B" "$r"
check "cambio sin commit en un remote también cuenta" "$([ "$rc" = 0 ] && es 'specs=1 '; echo $?)"
git -C "$r" checkout -q -- .

echo b >"$r/src/routes/clientes/+page.svelte"; commit "$r" clientes
correr bash "$B" "$r"
check "una carpeta tocada sin prueba bloquea aunque otra la tenga" "$([ "$rc" = 2 ] && es 'motivo=sin-spec$' && printf '%s' "$out" | grep -q 'src/routes/clientes'; echo $?)"

git -C "$r" checkout -q -b feat/y main
echo b >"$r/src/routes/clientes/+page.svelte"; commit "$r" clientes
correr bash "$B" "$r"
check "interfaz tocada sin ninguna prueba: sin-spec, exit 2" "$([ "$rc" = 2 ] && es '^BROWSER_CHECK=fail specs=0 .*motivo=sin-spec$'; echo $?)"

correr bash "$B" "$r" "$r/src/routes/pedidos/pedidos.e2e.ts"
check "spec explícito" "$([ "$rc" = 0 ] && es 'specs=1 '; echo $?)"

touch "$BC_ROJO"
correr bash "$B" "$r" "$r/src/routes/pedidos/pedidos.e2e.ts"
check "comando en rojo: fail, exit 1, muestra el error" "$([ "$rc" = 1 ] && es '^BROWSER_CHECK=fail specs=1 ' && printf '%s' "$out" | grep -q ERROR-DE-JUGUETE; echo $?)"
rm -f "$BC_ROJO"
check "el candado se libera" "$([ ! -e "$LOCAL_CI_LOCK" ]; echo $?)"

correr bash "$B" "$r"
check "árbol limpio: la línea lleva el sha del commit" "$(es ' sha=[0-9a-f]{7,} '; echo $?)"
echo x >>"$r/src/lib/util.ts"
correr bash "$B" "$r" "$r/src/routes/pedidos/pedidos.e2e.ts"
check "árbol con cambios sin commit: sha=sucio" "$([ "$rc" = 0 ] && es ' sha=sucio '; echo $?)"
git -C "$r" checkout -q -- .

correr bash -c "cd '$TMP' && bash '$B' '$r' src/routes/pedidos/pedidos.e2e.ts"
check "spec relativo se resuelve contra el repo indicado" "$([ "$rc" = 0 ] && grep -q "specs=$r/src/routes/pedidos/pedidos.e2e.ts\$" "$BC_LOG"; echo $?)"

correr env CI_BASE=no-existe bash "$B" "$r"
check "CI_BASE inexistente: exit 2" "$([ "$rc" = 2 ] && es 'motivo=base-no-existe$'; echo $?)"

git -C "$r" checkout -q -b feat/grupo main
mkdir -p "$r/src/routes/(app)/ventas" "$r/src/routes/(app)/otra"
echo a >"$r/src/routes/(app)/otra/otra.e2e.ts"
echo a >"$r/src/routes/(app)/grupo.e2e.ts"
echo a >"$r/src/routes/raiz.e2e.ts"
echo a >"$r/src/routes/(app)/ventas/+page.svelte"; commit "$r" ventas
correr bash "$B" "$r"
check "la prueba de la raíz o de un grupo no cubre a un feature sin prueba" "$([ "$rc" = 2 ] && es 'motivo=sin-spec$'; echo $?)"
echo a >"$r/src/routes/(app)/ventas/ventas.e2e.ts"; commit "$r" prueba
: >"$BC_LOG"; correr bash "$B" "$r"
check "feature dentro de un grupo: corre su prueba" "$([ "$rc" = 0 ] && grep -q 'specs=src/routes/(app)/ventas/ventas.e2e.ts$' "$BC_LOG"; echo $?)"

echo a >"$r/src/routes/(app)/+layout.svelte"; commit "$r" diseno
: >"$BC_LOG"; correr bash "$B" "$r"
check "diseño de un grupo: corre todas las pruebas del grupo" "$([ "$rc" = 0 ] && es 'specs=3 ' && grep -q 'otra.e2e.ts' "$BC_LOG" && grep -q 'grupo.e2e.ts' "$BC_LOG" && ! grep -q 'raiz.e2e.ts' "$BC_LOG"; echo $?)"
git -C "$r" checkout -q -b feat/grupo-vacio main
mkdir -p "$r/src/routes/(vacio)"
echo a >"$r/src/routes/(vacio)/+layout.svelte"; commit "$r" vacio
correr bash "$B" "$r"
check "diseño de un grupo sin ninguna prueba: sin-spec" "$([ "$rc" = 2 ] && es 'motivo=sin-spec$'; echo $?)"

git -C "$r" checkout -q -b feat/compartido main
mkdir -p "$r/src/lib/components"
echo a >"$r/src/lib/components/Caja.svelte"; commit "$r" caja
: >"$BC_LOG"; correr bash "$B" "$r"
check "componente compartido: corre todas las pruebas de src/routes" "$([ "$rc" = 0 ] && es 'specs=1 ' && grep -q 'pedidos.e2e.ts' "$BC_LOG"; echo $?)"

git -C "$r" checkout -q -b feat/borrar main
git -C "$r" rm -q -r src/routes/clientes; commit "$r" borrar
correr bash "$B" "$r"
check "pantalla borrada: nada que probar" "$([ "$rc" = 0 ] && es 'motivo=sin-interfaz$'; echo $?)"

mkdir -p "$TMP/bin"
cat >"$TMP/bin/gh" <<'GH'
#!/usr/bin/env bash
case "$*" in
  "pr view"*) printf 'cuerpo\nBROWSER_CHECK=viejo\n' ;;
  "pr edit"*) while [ $# -gt 0 ]; do [ "$1" = --body-file ] && cp "$2" "$GH_BODY"; shift; done ;;
  *) exit 1 ;;
esac
GH
chmod +x "$TMP/bin/gh"
export GH_BODY="$TMP/cuerpo.txt"
correr env PATH="$TMP/bin:$PATH" bash "$B" "$r" --pr 7
check "--pr deja la línea en el PR aun sin nada que correr" "$([ "$rc" = 0 ] && grep -q '^BROWSER_CHECK=pass .*motivo=sin-interfaz$' "$GH_BODY" && ! grep -q viejo "$GH_BODY" && grep -q '^cuerpo$' "$GH_BODY"; echo $?)"

git -C "$r" checkout -q feat/y
git -C "$r" checkout -q -b feat/vacio main
git -C "$r" rm -q -r src/routes/pedidos/pedidos.e2e.ts; commit "$r" sin-pruebas
git -C "$r" checkout -q -b feat/vacio2
echo a >"$r/src/lib/components.svelte"; commit "$r" compartido
correr env CI_BASE=feat/vacio bash "$B" "$r"
check "solo código compartido y ninguna prueba en el repo: sin-pantallas" "$([ "$rc" = 0 ] && es 'motivo=sin-pantallas$'; echo $?)"
git -C "$r" checkout -q feat/y

cat >"$r/doble.sh" <<'DOBLE'
#!/usr/bin/env bash
printf '\n  2 skipped\n'
DOBLE
correr bash "$B" "$r" "$r/src/routes/pedidos/pedidos.e2e.ts"
check "todas las pruebas saltadas: cero ejecutadas es fail" "$([ "$rc" = 1 ] && es '^BROWSER_CHECK=fail specs=1 .*motivo=sin-pruebas-ejecutadas$'; echo $?)"
printf '#!/usr/bin/env bash\nprintf "  1 skipped\\n  3 passed (2s)\\n"\n' >"$r/doble.sh"
correr bash "$B" "$r" "$r/src/routes/pedidos/pedidos.e2e.ts"
check "algunas saltadas y otras en verde: pass" "$([ "$rc" = 0 ] && es '^BROWSER_CHECK=pass '; echo $?)"
git -C "$r" checkout -q -- doble.sh

correr bash "$B" "$r" --bogus
check "argumento desconocido: exit 2" "$([ "$rc" = 2 ] && es 'motivo=argumento-desconocido$'; echo $?)"

rm "$r/.b-pipeline/project.json"
correr bash "$B" "$r" "$r/src/routes/pedidos/pedidos.e2e.ts"
check "sin playwright.config: sin-playwright, exit 2" "$([ "$rc" = 2 ] && es 'motivo=sin-playwright$'; echo $?)"

correr bash "$B" "$r" --crear
check "--crear deja config, fixtures, Region y el ignore de test-results" "$([ "$rc" = 0 ] && es '^BROWSER_CREADO=' && [ -f "$r/playwright.config.ts" ] && [ -f "$r/e2e/fixtures.ts" ] && [ -f "$r/src/lib/components/Region.svelte" ] && grep -q '^/test-results/$' "$r/.gitignore"; echo $?)"
correr bash "$B" "$r" --crear
check "--crear no pisa lo que existe" "$([ "$rc" = 0 ] && es 'ya-existe'; echo $?)"

tb="$TMP/tabla"
git init -q -b main "$tb"
mkdir -p "$tb/.b-pipeline" "$tb/src/routes/ops"
cp "$r/doble.sh" "$tb/doble.sh"
printf '{ "browser_check": "./doble.sh" }\n' >"$tb/.b-pipeline/project.json"
printf '{\n  "dependencies": {\n    "@bnexchile/data-table": "^1.0.0"\n  }\n}\n' >"$tb/package.json"
echo a >"$tb/src/routes/ops/+page.svelte"
echo a >"$tb/src/routes/ops/ops.e2e.ts"
commit "$tb" base
git -C "$tb" checkout -q -b feat/x
echo a >"$tb/src/routes/ops/columnas.ts"
echo a >"$tb/src/routes/ops/consulta.server.ts"
: >"$BC_LOG"; correr bash "$B" "$tb"
check "columnas o consulta de una tabla: corre la prueba de la pantalla" "$([ "$rc" = 0 ] && es 'specs=1 ' && grep -q '^specs=src/routes/ops/ops.e2e.ts$' "$BC_LOG"; echo $?)"
git -C "$tb" clean -qfd
mkdir -p "$tb/src/routes/ops/exportar" "$tb/src/routes/api/export"
echo a >"$tb/src/routes/ops/exportar/+server.ts"
: >"$BC_LOG"; correr bash "$B" "$tb"
check "solo la ruta de exportación: corre la prueba de la pantalla" "$([ "$rc" = 0 ] && es 'specs=1 ' && grep -q '^specs=src/routes/ops/ops.e2e.ts$' "$BC_LOG"; echo $?)"
git -C "$tb" clean -qfd
mkdir -p "$tb/src/routes/api/export"
echo a >"$tb/src/routes/api/export/+server.ts"
correr bash "$B" "$tb"
check "un +server.ts bajo api no es interfaz" "$([ "$rc" = 0 ] && es 'motivo=sin-interfaz$'; echo $?)"
git -C "$tb" clean -qfd
sed 's/1\.0\.0/1.1.0/' "$tb/package.json" >"$tb/p" && mv "$tb/p" "$tb/package.json"
: >"$BC_LOG"; correr bash "$B" "$tb"
check "otra versión del paquete: corre las pruebas de tabla" "$([ "$rc" = 0 ] && es 'specs=1 ' && grep -q 'ops.e2e.ts' "$BC_LOG"; echo $?)"

m="$TMP/mono"
git init -q -b main "$m"
mkdir -p "$m/.b-pipeline" "$m/apps/uno/src/routes/pedidos"
cp "$r/doble.sh" "$m/apps/uno/doble.sh"
printf '{ "browser_check": "./doble.sh" }\n' >"$m/.b-pipeline/project.json"
printf '{ "name": "mono" }\n' >"$m/package.json"
printf '{ "name": "uno" }\n' >"$m/apps/uno/package.json"
commit "$m" base
git -C "$m" checkout -q -b feat/x
echo a >"$m/apps/uno/src/routes/pedidos/+page.svelte"
echo a >"$m/apps/uno/src/routes/pedidos/pedidos.e2e.ts"
commit "$m" pantalla
: >"$BC_LOG"; correr bash "$B" "$m/apps/uno"
check "monorepo: corre las pruebas de la app indicada" "$([ "$rc" = 0 ] && es 'specs=1 ' && grep -q '^specs=src/routes/pedidos/pedidos.e2e.ts$' "$BC_LOG"; echo $?)"
correr bash "$B" "$m/apps/uno" --crear
check "monorepo: --crear deja los archivos en la app" "$([ "$rc" = 0 ] && [ -f "$m/apps/uno/playwright.config.ts" ] && [ -f "$m/apps/uno/e2e/fixtures.ts" ] && [ ! -e "$m/playwright.config.ts" ]; echo $?)"

correr bash "$B" "$TMP"
check "fuera de un repo git: exit 2" "$([ "$rc" = 2 ] && es 'motivo=no-es-repo-git$'; echo $?)"

echo ""
echo "browser-check.test: ok=$ok fails=$fails"
[ "$fails" = 0 ]
