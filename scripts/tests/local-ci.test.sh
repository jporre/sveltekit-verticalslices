#!/usr/bin/env bash
# Pruebas de scripts/local-ci.sh con un repo de juguete bajo un directorio temporal.
# El ci.sh de juguete anota en $CI_LOG el nivel, la base y los procesos de vitest que recibió.
# gh queda reemplazado por un doble que deja una marca: local-ci.sh no debe usar la red.
#
# Uso: bash scripts/tests/local-ci.test.sh
set -uo pipefail

L="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/local-ci.sh"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

unset CI_BASE VITEST_MAX_WORKERS CLAUDE_PLUGIN_ROOT PLUGIN_ROOT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=prueba GIT_AUTHOR_EMAIL=prueba@example.invalid
export GIT_COMMITTER_NAME=prueba GIT_COMMITTER_EMAIL=prueba@example.invalid
export CI_LOG="$TMP/ci.log" CI_ROJO="$TMP/rojo" LOCAL_CI_LOCK="$TMP/candado"
mkdir "$TMP/bin"
printf '#!/usr/bin/env bash\ntouch "%s"\nexit 1\n' "$TMP/gh-llamado" >"$TMP/bin/gh"
chmod +x "$TMP/bin/gh"
export PATH="$TMP/bin:$PATH"

ok=0; fails=0
check() { if [ "$2" = 0 ]; then echo "ok   - $1"; ok=$((ok + 1)); else echo "FAIL - $1"; echo "       rc=${rc:-} ult=${ult:-}"; fails=$((fails + 1)); fi; }
correr() { out="$("$@" 2>&1)"; rc=$?; ult="$(printf '%s\n' "$out" | tail -n 1)"; }
es() { printf '%s\n' "$ult" | grep -qE "$1"; }
corridas() { if [ -f "$CI_LOG" ]; then wc -l <"$CI_LOG" | tr -d ' '; else echo 0; fi; }
ultima() { tail -n 1 "$CI_LOG"; }
commit() { git -C "$1" add -A && git -C "$1" commit -q -m "$2"; }

# repo <nombre> [rama]: repo con un commit, package.json 1.0.0 y un ci.sh de juguete.
repo() {
  local r="$TMP/$1"
  git init -q -b "${2:-main}" "$r"
  printf '{\n  "name": "juguete",\n  "version": "1.0.0",\n  "license": "MIT"\n}\n' >"$r/package.json"
  cat >"$r/ci.sh" <<'EOF'
#!/usr/bin/env bash
echo "nivel=${1:-cambio} base=${CI_BASE:-sin-base} workers=${VITEST_MAX_WORKERS:-}" >>"$CI_LOG"
if [ -f "$CI_ROJO" ]; then echo "ERROR-DE-JUGUETE"; exit 1; fi
EOF
  chmod +x "$r/ci.sh"
  commit "$r" inicial
  echo "$r"
}
# con_origen <repo>: agrega un remoto local y publica la rama actual.
con_origen() {
  git init -q --bare "$1.origen.git"
  git -C "$1" remote add origin "$1.origen.git"
  git -C "$1" push -q -u origin HEAD 2>/dev/null
}
version() { sed -i.bak "s/\"version\": \"[^\"]*\"/\"version\": \"$2\"/" "$1/package.json" && rm -f "$1/package.json.bak"; }

# --- Uso -------------------------------------------------------------------------------------
correr bash "$L" "$TMP" cambio
[ "$rc" = 2 ] && es '^LOCAL_CI=fail nivel=cambio tree=- sha=- cache=0 secs=0 log=- motivo=no-es-repo-git$'
check "fuera de un repo git: exit 2, motivo=no-es-repo-git, línea completa" $?

R="$(repo base)"; con_origen "$R"
correr bash "$L" "$R" --skip-check
[ "$rc" = 2 ] && es '^LOCAL_CI=fail nivel=cambio tree=- sha=- cache=0 secs=0 log=- motivo=argumento-desconocido$'
check "flag viejo --skip-check: exit 2, motivo=argumento-desconocido" $?
[ "$(corridas)" = 0 ]; check "un error de uso no corre ci.sh" $?

# --- Nivel cambio ----------------------------------------------------------------------------
correr bash "$L" "$R" cambio
[ "$rc" = 0 ] && es '^LOCAL_CI=pass nivel=cambio tree=[0-9a-f]{40} sha=[0-9a-f]{7,} cache=0 secs=[0-9]+ log=/tmp/local-ci-cambio-[0-9a-f]+-[0-9]+\.log$'
check "cambio verde: exit 0 y línea final con todas las claves" $?
[ "$(ultima)" = "nivel=cambio base=origin/main workers=4" ]
check "cambio llama a ./ci.sh sin argumento, con CI_BASE=origin/main y 4 procesos de vitest" $?
[ ! -e "$TMP/gh-llamado" ]; check "la rama por defecto se resuelve sin llamar a gh" $?

correr bash "$L" "$R"
[ "$rc" = 0 ] && es '^LOCAL_CI=pass nivel=cambio tree=[0-9a-f]{40} sha=[0-9a-f]+ cache=1 secs=0 log=-$' && [ "$(corridas)" = 1 ]
check "segunda corrida sobre el mismo árbol: cache=1 y ci.sh no corre (nivel por defecto: cambio)" $?

correr bash "$L" "$R" --verde cambio
[ "$rc" = 0 ] && es 'LOCAL_CI=pass .* cache=1 '; check "--verde cambio con registro: exit 0" $?
correr bash "$L" "$R" --verde golive
[ "$rc" = 1 ] && es 'LOCAL_CI=fail nivel=golive .* motivo=sin-verde$' && [ "$(corridas)" = 1 ]
check "--verde golive sin registro: exit 1, motivo=sin-verde, no corre nada" $?

mkdir -p "$R/sub dir (x)"; echo a >"$R/sub dir (x)/a.txt"; commit "$R" "otro archivo"
(cd "$R/sub dir (x)" && VITEST_MAX_WORKERS=2 bash "$L" >"$TMP/salida" 2>&1); rc=$?; ult="$(tail -n 1 "$TMP/salida")"
[ "$rc" = 0 ] && es 'LOCAL_CI=pass nivel=cambio .* cache=0 ' && [ "$(ultima)" = "nivel=cambio base=origin/main workers=2" ]
check "commit nuevo pierde el verde; corre desde una subcarpeta con espacios y paréntesis; respeta VITEST_MAX_WORKERS" $?

# --- Rojo ------------------------------------------------------------------------------------
echo b >"$R/b.txt"; commit "$R" "cambio rojo"; touch "$CI_ROJO"
correr bash "$L" "$R" cambio
[ "$rc" = 1 ] && es '^LOCAL_CI=fail nivel=cambio tree=[0-9a-f]{40} sha=[0-9a-f]+ cache=0 secs=[0-9]+ log=/tmp/local-ci-'
check "cambio rojo: exit 1 y LOCAL_CI=fail" $?
printf '%s\n' "$out" | grep -q 'ERROR-DE-JUGUETE'; check "en rojo imprime la cola del log antes de la línea final" $?
log="$(printf '%s\n' "$ult" | sed 's/.* log=\([^ ]*\).*/\1/')"
grep -q 'ERROR-DE-JUGUETE' "$log"; check "la ruta de log= existe y tiene la salida de ci.sh" $?
rm -f "$CI_ROJO"
correr bash "$L" "$R" --verde cambio
[ "$rc" = 1 ]; check "un árbol rojo no queda registrado como verde" $?
correr bash "$L" "$R" cambio
[ "$rc" = 0 ] && es 'cache=0 '; check "después del arreglo el mismo árbol vuelve a correr y pasa" $?

# --- Árbol con cambios sin commit ----------------------------------------------------------
echo c >"$R/sin-commit.txt"
n="$(corridas)"
correr bash "$L" "$R" cambio
[ "$rc" = 0 ] && es '^LOCAL_CI=pass nivel=cambio tree=sucio '; check "archivo sin commit: tree=sucio y corre" $?
correr bash "$L" "$R" cambio
es 'tree=sucio .* cache=0 ' && [ "$(corridas)" = $((n + 2)) ]; check "un árbol sucio nunca se registra: la segunda corrida también corre" $?
correr bash "$L" "$R" --verde cambio
[ "$rc" = 1 ] && es 'motivo=sin-verde$'; check "--verde con árbol sucio: exit 1" $?
rm -f "$R/sin-commit.txt"

# --- Nivel integracion ---------------------------------------------------------------------
n="$(corridas)"
correr bash "$L" "$R" integracion
[ "$rc" = 2 ] && es '^LOCAL_CI=fail nivel=integracion tree=[0-9a-f]{40} sha=[0-9a-f]+ cache=0 secs=0 log=- motivo=falta-CI_BASE$' && [ "$(corridas)" = "$n" ]
check "integracion sin CI_BASE: exit 2, motivo=falta-CI_BASE, no corre" $?
correr env CI_BASE=no-existe-esta-rama bash "$L" "$R" integracion
[ "$rc" = 2 ] && es 'motivo=CI_BASE-no-existe$' && [ "$(corridas)" = "$n" ]
check "CI_BASE que no existe en el clon: exit 2, motivo=CI_BASE-no-existe" $?
previo="$(git -C "$R" rev-parse HEAD~2)"
correr env CI_BASE="$previo" bash "$L" "$R" integracion
[ "$rc" = 0 ] && es '^LOCAL_CI=pass nivel=integracion .* cache=0 ' && [ "$(ultima)" = "nivel=cambio base=$previo workers=" ]
check "integracion con CI_BASE: llama a ./ci.sh con esa base y sin límite de procesos" $?
[ ! -e "$LOCAL_CI_LOCK" ]; check "el candado se libera al terminar" $?
correr bash "$L" "$R" cambio
[ "$rc" = 0 ] && es 'nivel=cambio .* cache=1 '; check "un árbol verde en integracion cubre el nivel cambio" $?

# --- Nivel golive, detección de versión y herencia del verde -------------------------------
correr bash "$L" "$R" --verde golive
[ "$rc" = 1 ]; check "integracion no cubre golive" $?
correr bash "$L" "$R" golive
[ "$rc" = 0 ] && es '^LOCAL_CI=pass nivel=golive .* cache=0 ' && [ "$(ultima)" = "nivel=completo base=origin/main workers=" ]
check "golive llama a ./ci.sh completo" $?
correr bash "$L" "$R" --verde golive
[ "$rc" = 0 ]; check "--verde golive después de la suite completa: exit 0" $?

n="$(corridas)"
version "$R" 1.1.0; commit "$R" "v1.1.0"
correr bash "$L" "$R" --verde golive
[ "$rc" = 0 ] && es 'nivel=golive .* cache=1 '; check "el commit que solo cambia la línea version hereda el verde de su padre" $?
correr bash "$L" "$R" cambio
[ "$rc" = 0 ] && es '^LOCAL_CI=pass nivel=golive .* cache=1 secs=0 log=- motivo=version$' && [ "$(corridas)" = "$n" ]
check "versión distinta de la base: cambio sube a golive con motivo=version (y usa el verde heredado)" $?

version "$R" 1.2.0; echo d >"$R/d.txt"; commit "$R" "v1.2.0 con código"
correr bash "$L" "$R" --verde golive
[ "$rc" = 1 ]; check "un commit de versión que además cambia otro archivo no hereda el verde" $?
correr bash "$L" "$R" cambio
[ "$rc" = 0 ] && es '^LOCAL_CI=pass nivel=golive .* cache=0 .* motivo=version$' && [ "$(ultima)" = "nivel=completo base=origin/main workers=" ]
check "ese commit corre la suite completa aunque se pida cambio" $?

sed -i.bak 's/"license": "MIT"/"license": "ISC"/' "$R/package.json"; rm -f "$R/package.json.bak"; version "$R" 1.3.0; commit "$R" "v1.3.0 y licencia"
correr bash "$L" "$R" --verde golive
[ "$rc" = 1 ]; check "un commit que cambia version y otra línea de package.json no hereda el verde" $?

T="$(repo etiqueta)"; con_origen "$T"
git -C "$T" tag v2.0.0
correr bash "$L" "$T" cambio
[ "$rc" = 0 ] && es '^LOCAL_CI=pass nivel=golive .* motivo=version$' && [ "$(ultima)" = "nivel=completo base=origin/main workers=" ]
check "HEAD con etiqueta v<número>: cambio sube a golive" $?
git -C "$T" tag -d v2.0.0 >/dev/null; git -C "$T" tag version-interna
correr bash "$L" "$T" --verde cambio
[ "$rc" = 0 ] && es 'nivel=cambio '; check "una etiqueta que no es v<número> no sube el nivel" $?

# --- Candado ---------------------------------------------------------------------------------
echo e >"$T/e.txt"; commit "$T" "para candado"
mkdir "$LOCAL_CI_LOCK"; echo 999999 >"$LOCAL_CI_LOCK/pid"
correr bash "$L" "$T" golive
[ "$rc" = 0 ] && [ ! -e "$LOCAL_CI_LOCK" ]; check "candado de un proceso muerto: se descarta y corre" $?
echo f >"$T/f.txt"; commit "$T" "para candado vivo"
mkdir "$LOCAL_CI_LOCK"; echo $$ >"$LOCAL_CI_LOCK/pid"
(sleep 1; rm -rf "$LOCAL_CI_LOCK") &
t0=$(date +%s)
correr bash "$L" "$T" golive
wait
[ "$rc" = 0 ] && [ $(($(date +%s) - t0)) -ge 1 ] && [ ! -e "$LOCAL_CI_LOCK" ]
check "candado de un proceso vivo: espera su turno y después corre" $?
echo g >"$T/g.txt"; commit "$T" "cambio no espera"
mkdir "$LOCAL_CI_LOCK"; echo $$ >"$LOCAL_CI_LOCK/pid"
correr bash "$L" "$T" cambio
[ "$rc" = 0 ] && [ -d "$LOCAL_CI_LOCK" ]; check "cambio no toma ni espera el candado" $?
rm -rf "$LOCAL_CI_LOCK"

# --- Repos sin ci.sh, sin rama base, sin commits -------------------------------------------
S="$(repo sin-ci)"; git -C "$S" rm -q ci.sh; commit "$S" "sin ci"
n="$(corridas)"
correr bash "$L" "$S" cambio
[ "$rc" = 2 ] && es '^LOCAL_CI=fail nivel=cambio tree=[0-9a-f]{40} sha=[0-9a-f]+ cache=0 secs=0 log=- motivo=sin-ci.sh$' && [ "$(corridas)" = "$n" ]
check "repo sin ci.sh: exit 2, motivo=sin-ci.sh" $?

touch "$S/package-lock.json"
correr bash "$L" "$S" --crear-ci
[ "$rc" = 0 ] && [ "$ult" = "CI_CREADO=ci.sh pm=npm" ] && [ -x "$S/ci.sh" ] && grep -qx 'PM=npm' "$S/ci.sh" && bash -n "$S/ci.sh"
check "--crear-ci copia la plantilla, ejecutable, con el gestor que detecta bp_pm (npm por package-lock.json)" $?
echo '# marca' >>"$S/ci.sh"
correr bash "$L" "$S" --crear-ci
[ "$rc" = 0 ] && [ "$ult" = "CI_CREADO=ya-existe" ] && grep -q '# marca' "$S/ci.sh"; check "--crear-ci no pisa un ci.sh que ya existe" $?
rm -f "$S/ci.sh" "$S/package-lock.json"
printf '{\n  "name": "juguete",\n  "packageManager": "yarn@4.1.0"\n}\n' >"$S/package.json"
correr bash "$L" "$S" --crear-ci
[ "$ult" = "CI_CREADO=ci.sh pm=yarn" ] && grep -qx 'PM=yarn' "$S/ci.sh"; check "--crear-ci respeta packageManager de package.json" $?

B="$(repo sin-base trabajo)"
correr bash "$L" "$B" cambio
[ "$rc" = 0 ] && es '^LOCAL_CI=pass nivel=cambio ' && [ "$(ultima)" = "nivel=cambio base=sin-base workers=4" ]
check "repo sin rama base (sin remoto, sin main ni master): corre y no exporta CI_BASE" $?
correr env CI_BASE=HEAD bash "$L" "$B" --verde cambio
[ "$rc" = 0 ]; check "el verde no depende de la base" $?

M="$(repo rama-master master)"; con_origen "$M"
correr bash "$L" "$M" cambio
[ "$rc" = 0 ] && [ "$(ultima)" = "nivel=cambio base=origin/master workers=4" ]; check "rama por defecto master: CI_BASE=origin/master" $?

O="$(repo solo-local)"
correr bash "$L" "$O" cambio
[ "$rc" = 0 ] && [ "$(ultima)" = "nivel=cambio base=main workers=4" ]; check "repo sin remoto: la base es la rama local por defecto" $?

mkdir -p "$O/.b-pipeline"
printf '{"base_branch": "desarrollo", "ci_cambio": "echo propio-cambio >>\\"$CI_LOG\\"", "ci_golive": "echo propio-golive >>\\"$CI_LOG\\"; exit 3"}\n' >"$O/.b-pipeline/project.json"
git -C "$O" branch desarrollo; git -C "$O" rm -q ci.sh; commit "$O" "claves ci"
correr bash "$L" "$O" cambio
[ "$rc" = 0 ] && [ "$(ultima)" = "propio-cambio" ]; check "clave ci_cambio de project.json reemplaza a ./ci.sh (no hace falta ci.sh)" $?
correr bash "$L" "$O" golive
[ "$rc" = 1 ] && es '^LOCAL_CI=fail nivel=golive ' && [ "$(ultima)" = "propio-golive" ]; check "clave ci_golive: su código de salida decide el resultado" $?
correr env CI_BASE=HEAD~1 bash "$L" "$O" integracion
[ "$rc" = 2 ] && es 'motivo=sin-ci.sh$'; check "nivel sin clave propia y sin ci.sh: motivo=sin-ci.sh" $?

N="$(repo no-ejecutable)"; chmod -x "$N/ci.sh"; commit "$N" "sin bit de ejecución" 2>/dev/null
correr bash "$L" "$N" cambio
[ "$rc" = 0 ] && es 'LOCAL_CI=pass '; check "ci.sh sin bit de ejecución: corre con bash" $?

V="$TMP/vacio"; git init -q -b main "$V"; cp "$R/ci.sh" "$V/ci.sh"
correr bash "$L" "$V" cambio
[ "$rc" = 0 ] && es '^LOCAL_CI=pass nivel=cambio tree=sucio sha=sin-commits cache=0 ' && [ "$(ultima)" = "nivel=cambio base=sin-base workers=4" ]
check "repo sin commits: corre, tree=sucio, sha=sin-commits" $?
correr bash "$L" "$V" --verde cambio
[ "$rc" = 1 ]; check "repo sin commits: nunca queda verde" $?

# --- Worktrees y tamaño del registro -------------------------------------------------------
W="$(repo con-worktree)"
correr bash "$L" "$W" cambio
git -C "$W" worktree add -q --detach "$TMP/otro worktree" HEAD
n="$(corridas)"
correr bash "$L" "$TMP/otro worktree" cambio
[ "$rc" = 0 ] && es 'cache=1 ' && [ "$(corridas)" = "$n" ]; check "el registro de árboles verdes se comparte entre worktrees" $?
i=0; while [ "$i" -lt 250 ]; do echo "arbol$i cambio fecha"; i=$((i + 1)); done >>"$W/.git/b-pipeline-ci-verde"
echo h >"$W/h.txt"; commit "$W" "para recorte"
correr bash "$L" "$W" cambio
[ "$(wc -l <"$W/.git/b-pipeline-ci-verde" | tr -d ' ')" = 200 ] && [ -z "$(git -C "$W" status --porcelain)" ]
check "el registro guarda las últimas 200 líneas y no ensucia el repo" $?

[ ! -e "$TMP/gh-llamado" ]; check "ninguna corrida llamó a gh" $?

echo "local-ci: $ok ok, $fails fail"
[ "$fails" -eq 0 ] || exit 1
echo "local-ci: OK"
