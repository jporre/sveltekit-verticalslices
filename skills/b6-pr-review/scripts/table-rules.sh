#!/usr/bin/env bash
# table-rules.sh — reglas mecánicas de las pantallas con @bnexchile/data-table (bash 3.2).
# Ejemplos y correcciones: ../references/table-rules.md
#
# Uso:  table-rules.sh <dir> [archivos...]   archivos relativos a <dir>; sin archivos, todo <dir>
#       table-rules.sh <dir> -               la lista de archivos llega por stdin
# Salida: TABLE_RULE=<regla> file=<ruta> line=<n>   (una por hallazgo)
#         TABLE_RULES=pass|fail findings=<n>        (última línea)
# Exit: 0 pass · 1 fail · 2 uso
set -uo pipefail

cd "${1:?Uso: table-rules.sh <dir> [archivos...|-]}" 2>/dev/null || { echo "table-rules.sh: no existe $1" >&2; exit 2; }
shift

if [ "${1:-}" = - ]; then
  lista="$(cat)"
elif [ $# -gt 0 ]; then
  lista="$(printf '%s\n' "$@")"
else
  lista="$(find . \( -name node_modules -o -name .svelte-kit -o -name build -o -name .git \) -prune -o -type f -print)"
fi
# Solo código; las pruebas pueden ordenar y sumar lo que quieran.
lista="$(printf '%s\n' "$lista" | sed 's|^\./||' | grep -E '\.(svelte|ts)$' | grep -vE '\.(e2e|test|spec)\.|\.d\.ts$|(^|/)tests?/' || true)"

# Carpeta de la pantalla: la del archivo o un padre que importe el paquete, sin salir del feature.
pantalla() {
  local d; d="$(dirname "$1")"
  while :; do
    if grep -qs "@bnexchile/data-table" "$d"/*.svelte "$d"/*.ts; then echo "$d"; return 0; fi
    d="$(dirname "$d")"
    case "$(basename "$d")" in .|routes|src|\(*\)) return 1 ;; esac
  done
}

# «<línea>:<sentencia>» sin comentarios; una cadena partida en varias líneas queda en una.
sentencias() {
  awk '
    {
      s = $0; out = ""
      while (s != "") {
        if (fin != "") {
          i = index(s, fin)
          if (!i) { s = ""; break }
          s = substr(s, i + length(fin)); fin = ""; continue
        }
        if (match(s, /(^|[ \t{;])(\/\/|\/\*)|<!--/)) {
          m = substr(s, RSTART, RLENGTH); out = out substr(s, 1, RSTART - 1)
          s = substr(s, RSTART + RLENGTH)
          if (m ~ /\/\/$/) s = ""
          else if (m ~ /\/\*$/) fin = "*/"
          else fin = "-->"
          if (m ~ /^[ \t{;]/) out = out substr(m, 1, 1)
          continue
        }
        out = out s; s = ""
      }
      if (out ~ /^[ \t]*\??\./ && buf != "") { sub(/^[ \t]*/, "", out); buf = buf out; next }
      if (out ~ /^[ \t]*$/) next
      if (buf != "") print n ":" buf
      buf = out; n = NR
    }
    END { if (buf != "") print n ":" buf }
  ' "$1"
}

hallazgos=""
hallar() { hallazgos="$hallazgos
TABLE_RULE=$1 file=$2 line=$3"; }

# Bloque bt1-modo de la pantalla: clave «modo», «filas», etc.
dato() { printf '%s\n' "$bloque" | sed -n "s/^[[:space:]]*$1:[[:space:]]*//p" | head -1 | sed 's/[[:space:]]*$//'; }

evidencia_completa() {
  [ "$(dato modo)" = client ] && [ "$(dato motivo)" = ventaja-medida ] \
    && dato filas | grep -qE '^[0-9]+$' && dato bytes | grep -qE '^[0-9]+$' \
    && dato cambios | grep -qE '[^-]' && [ "$(dato permisos-por-fila)" = no ] \
    && dato medicion | grep -qE '[^-]' && dato decidido | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' \
    && ! grep -qsE '(^|[^A-Za-z_])aggregates:' "$1"/*.ts "$1"/*.svelte
}

vistas=" "; modo=server
while IFS= read -r f; do
  [ -f "$f" ] || continue
  d="$(pantalla "$f")" || continue

  # Modo y evidencia: una vez por pantalla, aunque solo cambie uno de sus archivos.
  bloque="$(cat "$d"/*.svelte 2>/dev/null | awk '/^[ \t]*bt1-modo[ \t]*$/{p=1;next} /-->/{p=0} p')"
  cliente=""
  for s in "$d"/*.svelte "$d"/*.ts; do
    [ -f "$s" ] || continue
    case "$s" in *.e2e.ts|*.test.ts|*.spec.ts) continue ;; esac
    l="$(sentencias "$s" | grep -E "mode:[[:space:]]*['\"]client['\"]" | head -1 | cut -d: -f1)"
    if [ -n "$l" ]; then cliente="${s#./} $l"; break; fi
  done
  if [ -z "$cliente" ] && [ "$(dato modo)" = client ]; then
    s="$(grep -lE '^[[:space:]]*bt1-modo' "$d"/*.svelte | head -1)"
    cliente="${s#./} $(grep -nE '^[[:space:]]*modo:' "$s" | head -1 | cut -d: -f1)"
  fi
  modo=server
  if [ -n "$cliente" ]; then
    modo=client
    case "$vistas" in
      *" $d "*) ;;
      *) evidencia_completa "$d" || hallar tabla-client-sin-evidencia "${cliente% *}" "${cliente##* }" ;;
    esac
  fi
  vistas="$vistas$d "

  entrada=0; case "$f" in *.remote.ts|*+server.ts) entrada=1 ;; esac
  navegador=1; case "$f" in *.server.ts|*.remote.ts|*+server.ts|server/*|*/server/*) navegador=0 ;; esac
  # En una ruta, la descarga también se reconoce por la llamada o la carpeta, y exige un permiso.
  ruta=0; case "$f" in *+server.ts) ruta=1 ;; esac
  carpeta=0; case "/$f" in */export*/+server.ts|*/descarg*/+server.ts) carpeta=1 ;; esac

  while read -r regla l; do
    [ -n "$regla" ] && hallar "$regla" "$f" "$l"
  done <<SALIDA
$(sentencias "$f" | awk -v modo="$modo" -v entrada="$entrada" -v navegador="$navegador" -v ruta="$ruta" -v carpeta="$carpeta" '
  BEGIN {
    # items, data y datos son nombres genéricos (un menú, page.data): solo cuentan si reciben filas.
    filas = "rows|filas|registros|resultados|docs|documentos|current"
    # Lo que puede ir entre las filas y su .sort o .filter sin que dejen de serlo.
    paso = "([]!?)]|[ \t]*([?][?]|[|][|])[ \t]*\\[\\]|[?]?[.](slice|concat|map|flatMap|flat|values|toReversed|reverse)\\(([^()]|\\([^()]*\\))*\\))"
  }
  function sobre_filas(t) { return t ~ ("(^|[^A-Za-z0-9_$])(" filas ")[]!?)]*[.]") || t ~ /toArray\(\)\)+[.]?$/ }
  function directo(t) { return t ~ ("(^|[^A-Za-z0-9_$])(" filas ")" paso "*[.]$") || t ~ /toArray\(\)\)+[.]$/ }
  function cerrar() {
    if (bajada && !((ruta ? permiso : auth) && alcance)) print "tabla-descarga-sin-autorizacion " bajada
    bajada = 0; auth = 0; permiso = 0; alcance = 0
  }
  {
    n = $0; sub(/:.*/, "", n); t = substr($0, length(n) + 2)

    # Nombres que reciben filas: desde aquí cuentan como filas.
    if (match(t, /(const|let)[ \t]+[A-Za-z_][A-Za-z0-9_]*[ \t]*=/) || match(t, /(^|[;{])[ \t]*(items|data|datos)[ \t]*=/)) {
      v = substr(t, RSTART, RLENGTH); sub(/^[;{]?[ \t]*((const|let)[ \t]+)?/, "", v); sub(/[ \t]*=$/, "", v)
      r = substr(t, RSTART + RLENGTH)
      if (r !~ /get_(opciones|sesion|pantalla|version|totales)/ && r !~ /[.](reduce|length|find)/ &&
          (r ~ /[.]rows([^A-Za-z0-9_]|$)/ || r ~ /[.]toArray\(\)/ || r ~ /get_[a-z0-9_]+\(/))
        filas = filas "|" v
    }

    if (modo == "server" && navegador) {
      resto = t; antes = ""
      while (match(resto, /[.](sort|toSorted|filter)\(/)) {
        op = substr(resto, RSTART, RLENGTH); antes = antes substr(resto, 1, RSTART - 1) "."
        resto = substr(resto, RSTART + RLENGTH)
        cursor = antes ~ /[.](find|aggregate)\(/ && antes !~ /toArray/
        if (!cursor && resto !~ /^[ \t]*[{]/ && directo(antes)) { print "tabla-orden-en-navegador " n; break }
        antes = antes substr(op, 2)
      }
    }

    if (match(t, /[.]reduce(<[^>]*>)?\(/) && sobre_filas(substr(t, 1, RSTART)))
      print "tabla-suma-en-javascript " n
    else if (match(t, "for[ \t]*\\([ \t]*(const|let)[ \t]+[A-Za-z_][A-Za-z0-9_]*[ \t]+of[ \t]+[^)]*(" filas ")[^A-Za-z0-9_]")) {
      v = t; sub(/.*for[ \t]*\([ \t]*(const|let)[ \t]+/, "", v); sub(/[ \t]+of[ \t].*/, "", v); bucle = v; lb = n
    }
    if (bucle != "" && n - lb <= 8 && t ~ ("[+]=[^;]*(^|[^A-Za-z0-9_])" bucle "[.]")) {
      print "tabla-suma-en-javascript " n; bucle = ""
    }

    # Archivo armado en el navegador con las filas: no pasa por el servidor.
    if (navegador && t ~ /new Blob\(|text\/csv|data:application/) print "tabla-descarga-sin-autorizacion " n

    if (entrada) {
      if (t ~ /^[ \t]*export[ \t]/) {
        cerrar(); dentro = 1
        if (t ~ /export[ \t]+(const|async function|function)[ \t]+[a-z_]*(export|descarg|download)/) bajada = n
        if (carpeta && t ~ /export[ \t]+(const|async function|function)[ \t]+(GET|POST|PUT|PATCH|fallback)([^A-Za-z0-9_]|$)/) bajada = n
      }
      if (ruta && t ~ /exportar[A-Za-z0-9_]*\(/ && dentro && !bajada) bajada = n
      if (t ~ /xlsxResponse|xlsxStream|exportSchema|text\/csv|[Cc]ontent-[Dd]isposition|spreadsheetml/ && dentro && !bajada) bajada = n
      if (t ~ /(require[A-Za-z]*|quien)\(|locals[.]user/) auth = 1
      if (t ~ /require[A-Za-z]*(Permi|Role|Rol|Scope)[A-Za-z]*\(|require[A-Za-z]*\([ \t]*["\047]/) permiso = 1
      if (t ~ /quien|organizacion|[Tt]enant|empresa|(^|[^A-Za-z])org([^a-z]|$)|(usuario|user)[.]id/) alcance = 1
    }
  }
  END { cerrar() }
')
SALIDA
done <<LISTA
$lista
LISTA

hallazgos="$(printf '%s\n' "$hallazgos" | grep . | awk '!v[$0]++' || true)"
if [ -z "$hallazgos" ]; then echo "TABLE_RULES=pass findings=0"; exit 0; fi
printf '%s\n' "$hallazgos"
echo "TABLE_RULES=fail findings=$(printf '%s\n' "$hallazgos" | wc -l | tr -d ' ')"
exit 1
