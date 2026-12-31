#!/usr/bin/env bash
# browser-check.sh — corre en un navegador real las pruebas *.e2e.ts del cambio y deja una línea
# legible por máquina. Es la prueba en navegador de todo cambio de interfaz o de remote functions.
# El plugin no trae pruebas propias: corre las del repo con Playwright (bash 3.2).
#
# Uso:  browser-check.sh [dir] [spec.e2e.ts ...] [--pr <N>]
#       En un monorepo [dir] es la carpeta de la app (la que tiene package.json).
#       browser-check.sh [dir] --crear     crea playwright.config.ts, e2e/fixtures.ts y
#                                          src/lib/components/Region.svelte desde templates/ si faltan,
#                                          y agrega /test-results/ a .gitignore
#
# Qué pruebas corre:
#   - Con specs: esas (ruta relativa a [dir] o al directorio actual).
#   - Sin specs: los *.e2e.ts de la carpeta de cada .svelte o *.remote.ts tocado bajo src/routes; si la
#     carpeta no tiene, sube hasta la primera que tenga, sin salir del feature (no usa la prueba de
#     src/routes ni la de un grupo «(x)»). Un archivo tocado directamente en src/routes o en un grupo
#     «(x)» (un +layout.svelte) corre todas las pruebas de esa carpeta hacia abajo.
#     Un .svelte o *.remote.ts tocado fuera de src/routes (un componente compartido) corre todas las
#     pruebas de src/routes.
#     columnas.ts, consulta.server.ts y el +server.ts de una carpeta export* o descarg* (fuera de
#     src/routes/api) cuentan como tocados.
#     Cambiar la versión de @bnexchile/data-table en package.json corre todas las pruebas de src/routes.
#     «Tocado» = diferencia contra la base (CI_BASE, o la rama por defecto), cambios sin commit y
#     archivos nuevos. Un archivo borrado no cuenta.
#   - El cambio no toca nada de eso ni ningún .svelte ni *.remote.ts bajo src: no hay nada que probar (motivo=sin-interfaz).
#   - Una carpeta de ruta tocada sin prueba, propia o de su feature: motivo=sin-spec, exit 2.
#     La prueba se escribe con la pantalla.
#   - Solo se tocó código compartido y el repo todavía no tiene ninguna prueba: motivo=sin-pantallas (pass).
#
# Servidor: con ./dev.sh (worktree de b1) usa su puerto, exporta E2E_ORIGIN y levanta el servidor
# si nadie escucha; lo detiene al terminar. Sin dev.sh, el playwright.config del repo decide.
# Un puerto ocupado por otro checkout es motivo=puerto-ajeno: ese servidor sirve otra rama.
#
# Si todas las pruebas quedan saltadas, no se ejecutó ninguna: fail, motivo=sin-pruebas-ejecutadas.
#
# Comando por defecto: <pm> exec playwright test <specs> --workers=1 --reporter=line.
# Otro comando: clave browser_check de .b-pipeline/project.json (recibe los specs como argumentos).
# Una corrida pesada a la vez por máquina: comparte el candado de local-ci.sh.
#
# --pr <N> escribe la línea final en el cuerpo del PR (reemplaza la anterior), también cuando
# no hubo nada que correr.
#
# Última línea, siempre:
#   BROWSER_CHECK=pass|fail specs=<n> sha=<HEAD|sucio|sin-commits|-> secs=<s> log=<ruta|-> [motivo=<m>]
# sha=sucio: había cambios sin commit; esa línea no sirve de evidencia de un commit.
# Exit: 0 pass · 1 fail · 2 uso o preparación (motivo dice cuál).
set -uo pipefail
PLUGIN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$PLUGIN/scripts/lib.sh"

dir=""; modo=correr; pr=""; sha=-; n=0; specs=()
origen="$(pwd)"

terminar() { # terminar <pass|fail> <secs> <log> [motivo] [exit]: imprime la línea, la deja en el PR y sale
  local final="BROWSER_CHECK=$1 specs=$n sha=$sha secs=$2 log=$3${4:+ motivo=$4}" cuerpo
  if [ -n "$pr" ] && [ "$sha" != - ]; then
    cuerpo="$(mktemp)"
    if gh pr view "$pr" --json body -q .body >"$cuerpo" 2>/dev/null; then
      grep -v '^BROWSER_CHECK=' "$cuerpo" >"$cuerpo.nuevo" || true
      printf '\n%s\n' "$final" >>"$cuerpo.nuevo"
      gh pr edit "$pr" --body-file "$cuerpo.nuevo" >/dev/null 2>&1 || final="$final pr=sin-actualizar"
    else
      final="$final pr=sin-actualizar"
    fi
    rm -f "$cuerpo" "$cuerpo.nuevo"
  fi
  echo "$final"
  if [ -n "${5:-}" ]; then exit "$5"; fi
  if [ "$1" = pass ]; then exit 0; else exit 1; fi
}

while [ $# -gt 0 ]; do
  case "$1" in
    --crear) modo=crear ;;
    --pr) pr="${2:-}"; shift ;;
    -*) terminar fail 0 - argumento-desconocido 2 ;;
    *) if [ -z "$dir" ] && [ "${#specs[@]}" -eq 0 ] && [ -d "$1" ]; then dir="$1"; else specs+=("$1"); fi ;;
  esac
  shift
done
cd "${dir:-.}" 2>/dev/null && repo="$(git rev-parse --show-toplevel 2>/dev/null)" \
  || terminar fail 0 - no-es-repo-git 2
# En un monorepo el proyecto es la app: la primera carpeta con package.json hacia arriba.
root="$(pwd -P)"
while [ "$root" != "$repo" ] && [ ! -f "$root/package.json" ]; do root="$(dirname "$root")"; done
cd "$root" || terminar fail 0 - no-es-repo-git 2
i=0
while [ "$i" -lt "${#specs[@]}" ]; do
  s="${specs[$i]}"
  case "$s" in
    /*) ;;
    *) if [ -e "$root/$s" ]; then specs[$i]="$root/$s"; elif [ -e "$origen/$s" ]; then specs[$i]="$origen/$s"; fi ;;
  esac
  i=$((i + 1))
done
pm="$(bp_pm .)"
case "$pm" in npm) pmx="npx --no-install" ;; bun) pmx="bunx" ;; *) pmx="$pm exec" ;; esac

if [ "$modo" = crear ]; then
  creados=""
  copiar() { # copiar <plantilla> <destino>
    [ -e "$2" ] && return 0
    mkdir -p "$(dirname "$2")" && sed "s/pnpm exec vite/$pmx vite/" "$PLUGIN/templates/$1" >"$2" && creados="$creados $2"
  }
  ls playwright.config.* >/dev/null 2>&1 || copiar playwright.config.ts playwright.config.ts
  copiar e2e/fixtures.ts e2e/fixtures.ts
  copiar Region.svelte src/lib/components/Region.svelte
  if ! grep -qE '^/?test-results/?$' .gitignore 2>/dev/null; then
    echo '/test-results/' >>.gitignore && creados="$creados .gitignore"
  fi
  echo "BROWSER_CREADO=${creados:- ya-existe} pm=$pm"
  exit 0
fi

g() { git -c core.quotePath=false "$@"; }
sha="$(git rev-parse --short HEAD 2>/dev/null)" || sha=sin-commits
if [ "$sha" != sin-commits ] && [ -n "$(git status --porcelain 2>/dev/null)" ]; then sha=sucio; fi
existe() { git rev-parse -q --verify "$1^{commit}" >/dev/null 2>&1; }
agregar() { case " ${specs[*]:-} " in *" $1 "*) ;; *) specs+=("$1") ;; esac; }

if [ "${#specs[@]}" -eq 0 ]; then
  base=""
  if [ -n "${CI_BASE:-}" ]; then
    existe "$CI_BASE" || terminar fail 0 - base-no-existe 2
    base="$CI_BASE"
  else
    rama="$(gh() { return 1; }; bp_default_branch 2>/dev/null || true)"
    if [ -n "$rama" ]; then
      if existe "origin/$rama"; then base="origin/$rama"; elif existe "$rama"; then base="$rama"; fi
    fi
  fi
  if [ -z "$base" ] && [ "$sha" != sin-commits ]; then terminar fail 0 - sin-base 2; fi
  mb=""
  [ -n "$base" ] && mb="$(git merge-base HEAD "$base" 2>/dev/null || echo "$base")"
  tocados="$({
    {
      [ -n "$mb" ] && g diff --name-only --relative --diff-filter=d "$mb" 2>/dev/null
      g ls-files --others --exclude-standard
    } | grep '^src/' | bp_ui_files
    # Otra versión del paquete cambia todas las tablas: cuenta como código compartido.
    [ -n "$mb" ] && g diff -U0 "$mb" -- package.json 2>/dev/null | grep -qE '^[+-][[:space:]]*"@bnexchile/data-table"' && echo package.json
  } | sort -u)"
  [ -n "$tocados" ] || terminar pass 0 - sin-interfaz

  sin_prueba=""; compartido=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$f" in src/routes/*) ;; *) compartido=1; continue ;; esac
    inicio="$(dirname "$f")"; d="$inicio"; hallado=""
    # Un archivo directo de src/routes o de un grupo «(x)» (un +layout) es de todas las pantallas de abajo.
    case "$(basename "$inicio")" in
      routes|\(*\))
        abajo="$(find "$inicio" -name '*.e2e.ts' 2>/dev/null | sort)"
        if [ -n "$abajo" ]; then
          while IFS= read -r s; do agregar "$s"; done <<ABAJO
$abajo
ABAJO
        else
          sin_prueba="$sin_prueba
$inicio"
        fi
        continue ;;
    esac
    while [ "$d" != src ] && [ "$d" != . ]; do
      if ls "$d"/*.e2e.ts >/dev/null 2>&1; then hallado="$d"; break; fi
      d="$(dirname "$d")"
      # No salir del feature: la prueba de src/routes o de un grupo «(x)» es de otra pantalla.
      case "$(basename "$d")" in routes|\(*\)) break ;; esac
    done
    if [ -n "$hallado" ]; then
      for s in "$hallado"/*.e2e.ts; do agregar "$s"; done
    else
      sin_prueba="$sin_prueba
$inicio"
    fi
  done <<EOF
$tocados
EOF
  if [ -n "$sin_prueba" ]; then
    echo "Sin prueba de navegador (*.e2e.ts): $(printf '%s\n' "$sin_prueba" | grep . | sort -u | tr '\n' ' ')"
    n="${#specs[@]}"; terminar fail 0 - sin-spec 2
  fi
  if [ "$compartido" = 1 ]; then
    while IFS= read -r s; do [ -n "$s" ] && agregar "$s"; done <<EOF
$(find src/routes -name '*.e2e.ts' 2>/dev/null | sort)
EOF
    [ "${#specs[@]}" -gt 0 ] || terminar pass 0 - sin-pantallas
  fi
fi
n="${#specs[@]}"

cmd="$(bp_project browser_check)"
if [ -z "$cmd" ]; then
  ls playwright.config.* >/dev/null 2>&1 || terminar fail 0 - sin-playwright 2
  cmd="$pmx playwright test --workers=1 --reporter=line"
  # Playwright lee cada argumento como expresión regular: «(app)» y «[id]» se escapan.
  i=0
  while [ "$i" -lt "$n" ]; do
    specs[$i]="$(printf '%s' "${specs[$i]}" | sed 's/[][().*+?^${}|\\]/\\&/g')"
    i=$((i + 1))
  done
fi

# Una corrida pesada a la vez por máquina. Un candado sin dueño vivo se descarta.
candado="${LOCAL_CI_LOCK:-/tmp/b-pipeline-ci.lock}"
until mkdir "$candado" 2>/dev/null; do
  dueno="$(cat "$candado/pid" 2>/dev/null || true)"
  if [ -n "$dueno" ] && ! kill -0 "$dueno" 2>/dev/null; then rm -rf "$candado"; continue; fi
  if [ -z "$dueno" ] && [ -n "$(find "$candado" -maxdepth 0 -mmin +1 2>/dev/null)" ]; then rm -rf "$candado"; continue; fi
  sleep 2
done
echo $$ >"$candado/pid"
servidor=""
limpiar() { [ -n "$servidor" ] && kill "$servidor" 2>/dev/null; rm -rf "$candado"; }
trap limpiar EXIT

log="/tmp/browser-check-$(git rev-parse --short HEAD 2>/dev/null || echo x)-$$.log"
t0=$(date +%s)

if [ -z "${E2E_ORIGIN:-}" ] && [ -x ./dev.sh ]; then
  puerto="$(sed -n 's/.*--port \([0-9][0-9]*\).*/\1/p' dev.sh | head -1)"
  if [ -n "$puerto" ]; then
    export E2E_ORIGIN="http://localhost:$puerto"
    escucha="$(lsof -tiTCP:"$puerto" -sTCP:LISTEN 2>/dev/null | head -1)"
    if [ -n "$escucha" ]; then
      cwd="$(lsof -a -p "$escucha" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | head -1)"
      [ "$cwd" = "$root" ] || terminar fail 0 - puerto-ajeno 2
    else
      ./dev.sh >"$log.servidor" 2>&1 &
      servidor=$!
      i=0
      until lsof -tiTCP:"$puerto" -sTCP:LISTEN >/dev/null 2>&1; do
        i=$((i + 1))
        if [ "$i" -gt 120 ] || ! kill -0 "$servidor" 2>/dev/null; then
          tail -n 20 "$log.servidor"; terminar fail $(($(date +%s) - t0)) "$log.servidor" servidor-no-levanta 2
        fi
        sleep 1
      done
    fi
  fi
fi

if bash -c "$cmd \"\$@\"" browser-check "${specs[@]}" >"$log" 2>&1; then st=pass; else st=fail; fi
# Saltar todas las pruebas termina en 0: eso es no haber probado nada.
motivo=""
if [ "$st" = pass ] && grep -qE '^ *[0-9]+ (skipped|did not run)' "$log" && ! grep -qE '^ *[0-9]+ (passed|flaky)' "$log"; then
  st=fail; motivo=sin-pruebas-ejecutadas
fi
[ "$st" = fail ] && grep -vE '^\[WebServer\] *$|^$' "$log" | tail -n 40
terminar "$st" $(($(date +%s) - t0)) "$log" "$motivo"
