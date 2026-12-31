#!/usr/bin/env bash
# check.sh — comprueba los criterios de un caso de evals.json sobre una aplicación (bash 3.2).
#
# Uso:  check.sh <caso> <directorio-de-la-aplicación>
#       check.sh --formato
# Salida: EVAL_CHECK=ok|fail caso=<name> id=<id>   (una por criterio)
#         EVAL=pass|fail caso=<name> ok=<n> fails=<n>   (última línea)
#         EVALS_FORMAT=pass|fail                        (con --formato)
# Exit: 0 pass · 1 fail · 2 uso
# EVAL_BASE: commit contra el que check-slice.sh compara (HEAD por defecto; define el commit
# anterior a la generación si la pantalla ya está confirmada). EVALS_FILE: otro evals.json.
set -uo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ARCHIVO="${EVALS_FILE:-$AQUI/evals.json}"
export PLUGIN_ROOT="$(cd "$AQUI/../../.." && pwd)"
export CLAUDE_PLUGIN_ROOT="$PLUGIN_ROOT"

uso() { echo "Uso: check.sh <caso> <directorio-de-la-aplicación> | check.sh --formato" >&2; exit 2; }

if [ "${1:-}" = --formato ]; then
  [ $# = 1 ] || uso
  if python3 -I - "$ARCHIVO" <<'PY'
import json, sys
NOMBRES = {"lectura-server", "catalogo-client-con-evidencia", "client-sin-evidencia", "postgresql",
           "mongodb", "agrupacion", "exportacion", "edicion"}
TIPOS = {"existe": ["path"], "patron": ["path", "regex"], "sin_patron": ["path", "regex"], "comando": ["command"]}
errores = []
def texto(o, k): return isinstance(o.get(k), str) and o[k].strip() != ""
try:
    datos = json.load(open(sys.argv[1], encoding="utf-8"))
    casos = datos["evals"]
    if datos.get("skill_name") != "bt1-data-table": errores.append("skill_name distinto de bt1-data-table")
    nombres = [c.get("name") for c in casos]
    if len(casos) != 8 or set(nombres) != NOMBRES: errores.append("se esperan los ocho casos: " + ", ".join(sorted(NOMBRES)))
    for campo in ("id", "route"):
        valores = [c.get(campo) for c in casos]
        if len(set(valores)) != len(valores): errores.append(f"{campo} repetido")
    for c in casos:
        n = c.get("name")
        if not isinstance(c.get("id"), int): errores.append(f"{n}: falta id")
        for k in ("name", "prompt", "expected_output", "route"):
            if not texto(c, k): errores.append(f"{n}: falta {k}")
        if not isinstance(c.get("files"), list): errores.append(f"{n}: falta files")
        if c.get("app") not in ("postgres", "mongo"): errores.append(f"{n}: app no válida")
        ruta = str(c.get("route"))
        if not ruta.startswith("src/routes/"): errores.append(f"{n}: route fuera de src/routes/")
        if ruta not in str(c.get("prompt")): errores.append(f"{n}: el pedido no nombra {ruta}")
        criterios = c.get("assertions") or []
        if not criterios: errores.append(f"{n}: sin criterios")
        ids = [a.get("id") for a in criterios]
        if len(set(ids)) != len(ids): errores.append(f"{n}: id de criterio repetido")
        for a in criterios:
            tipo = a.get("type")
            if tipo not in TIPOS: errores.append(f"{n}/{a.get('id')}: tipo desconocido {tipo}"); continue
            for k in ["id", "text"] + TIPOS[tipo]:
                if not texto(a, k) or "\n" in a[k]: errores.append(f"{n}/{a.get('id')}: falta {k}")
except (OSError, ValueError, KeyError, TypeError, AttributeError) as e:
    errores.append(f"no se puede leer: {e!r}")
for e in errores: print(e, file=sys.stderr)
sys.exit(1 if errores else 0)
PY
  then echo "EVALS_FORMAT=pass"; exit 0; fi
  echo "EVALS_FORMAT=fail"; exit 1
fi

[ $# = 2 ] || uso
caso="$1"
cd "$2" 2>/dev/null || { echo "check.sh: no existe $2" >&2; exit 2; }

# Un criterio por línea: id, tipo, ruta, regex o comando; {route} ya reemplazado.
criterios="$(python3 -I - "$ARCHIVO" "$caso" <<'PY'
import json, sys
for c in json.load(open(sys.argv[1], encoding="utf-8"))["evals"]:
    if c["name"] == sys.argv[2]:
        for a in c["assertions"]:
            campos = [a["id"], a["type"], a.get("path", ""), a.get("regex") or a.get("command", "")]
            print("\x1f".join(x.replace("{route}", c["route"]) for x in campos))
PY
)" || exit 2
[ -n "$criterios" ] || { echo "check.sh: no hay un caso «${caso}» con criterios en $ARCHIVO" >&2; exit 2; }

# Código de grep sobre un archivo o sobre el código de una carpeta (sin las pruebas).
buscar() { grep -rqE --exclude='*.e2e.ts' -e "$2" -- "$1" 2>/dev/null; }

ok=0; fails=0
while IFS=$'\x1f' read -r id tipo ruta valor; do
  pasa=1
  case "$tipo" in
    existe) [ -f "$ruta" ] && pasa=0 ;;
    patron) buscar "$ruta" "$valor" && pasa=0 ;;
    # 1 es «no aparece»; 2 (ruta o regex inválida) no acredita nada.
    sin_patron) [ -e "$ruta" ] && { buscar "$ruta" "$valor"; [ $? = 1 ] && pasa=0; } ;;
    comando) bash -c "$valor" </dev/null >/dev/null 2>&1 && pasa=0 ;;
  esac
  if [ "$pasa" = 0 ]; then echo "EVAL_CHECK=ok caso=$caso id=$id"; ok=$((ok + 1))
  else echo "EVAL_CHECK=fail caso=$caso id=$id"; fails=$((fails + 1)); fi
done <<< "$criterios"

if [ "$fails" = 0 ]; then echo "EVAL=pass caso=$caso ok=$ok fails=0"; exit 0; fi
echo "EVAL=fail caso=$caso ok=$ok fails=$fails"
exit 1
