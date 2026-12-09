#!/usr/bin/env bash
# PreToolUse hook — bloquea los comandos que imprimen el contenido de un archivo .env o el entorno.
#
# Lee el JSON del hook por stdin. Si hay match imprime un mensaje corto a stderr y sale con 2
# (bloquea la tool). Para diagnosticar credenciales sin exponerlas: hooks/env-probe.sh.
#
# Matchers (ver hooks.json):
#   - Bash: por SEGMENTO del comando (se parte en saltos de línea ; | & ( ) `). Bloquea si el segmento
#           empieza con un verbo de volcado y recibe un .env sensible. Además `printenv` y `env` sin
#           asignaciones, solo en posición de comando.
#   - Read: bloquea file_path que apunte a un .env sensible.
#
# NO bloquea (no imprime valores secretos):
#   - cat .env.example / .env.sample, y cualquier .env* versionado por git
#   - source .env / . .env
#   - grep -c/-q/-l/-L sobre un .env; sed -i sobre un .env
#   - un verbo de volcado con la salida redirigida a un archivo (cat > .env.test <<EOF)
#   - env VAR=x cmd; env | grep -c X; env | wc -l
#   - texto dentro de un heredoc; la palabra env como argumento de otro comando
#
# Ante la duda (segmento raro, subshell) se bloquea.
set -euo pipefail

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
PROBE="${PLUGIN_ROOT}/hooks/env-probe.sh"

input="$(cat)"
# Salida rápida: sin la cadena "env" en la entrada no hay nada que revisar.
case "$input" in *env*) ;; *) exit 0 ;; esac

_field() {
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$input" | jq -r "$1 // \"\"" 2>/dev/null || true
  else
    printf '%s' "$input" | python3 -c '
import json, sys
try: d = json.load(sys.stdin)
except Exception: sys.exit()
for k in sys.argv[1].strip(".").split("."):
    d = d.get(k, "") if isinstance(d, dict) else ""
print(d or "")' "$1" 2>/dev/null || true
  fi
}

cmd="$(_field '.tool_input.command')"
file_path="$(_field '.tool_input.file_path')"
cwd="$(_field '.cwd')"

# ¿El texto contiene un path .env sensible? ".env" debe abrir token o path (descarta process.env, dotenv).
# Sensible = ".env" a secas o ".env.<sufijo>" con sufijo distinto de example y sample.
_is_sensitive_env_path() {
  local p="$1"
  if printf '%s' "$p" | grep -Eq '(^|[^A-Za-z0-9_])\.env([^A-Za-z0-9._-]|$)'; then
    return 0
  fi
  local m sfx
  while IFS= read -r m; do
    [ -z "$m" ] && continue
    sfx="${m##*.env.}"
    case "$sfx" in
      example|sample) ;;
      *) return 0 ;;
    esac
  done < <(printf '%s' "$p" | grep -Eo '(^|[^A-Za-z0-9_])\.env\.[A-Za-z0-9_-]+' || true)
  return 1
}

# ¿Todos los .env sensibles del texto son archivos versionados por git? Versionado = no es secreto.
_env_paths_tracked() {
  local text="$1" base="$2" tok abs n=0
  [ -n "$base" ] || return 1
  while IFS= read -r tok; do
    [ -z "$tok" ] && continue
    _is_sensitive_env_path "$tok" || continue
    case "$tok" in *'$'*|*'*'*|*'~'*|*'?'*) return 1 ;; esac
    case "$tok" in /*) abs="$tok" ;; *) abs="$base/$tok" ;; esac
    [ -f "$abs" ] || return 1
    git -C "$(dirname "$abs")" ls-files --error-unmatch -- "$(basename "$abs")" >/dev/null 2>&1 || return 1
    n=$((n + 1))
  done < <(printf '%s' "$text" | grep -Eo "[^[:space:]\"'=<>|;&()]*\.env[A-Za-z0-9._-]*" || true)
  [ "$n" -gt 0 ]
}

# ¿Este segmento es <verbo de volcado> ... <path .env sensible> y su salida va a la terminal?
BAD_SEG=""
_segment_dumps_env() {
  local seg="$1" w base
  while :; do
    seg="${seg#"${seg%%[![:space:]]*}"}"
    [ -z "$seg" ] && return 1
    w="${seg%%[[:space:]]*}"
    case "$w" in
      sudo|command|builtin|xargs|nice|nohup|time) seg="${seg#"$w"}"; continue ;;
      [A-Za-z_]*=*) seg="${seg#"$w"}"; continue ;;
    esac
    break
  done
  base="${w##*/}"
  case "$base" in
    cat|bat|less|more|head|tail|strings|xxd|od|nl|tac|grep|egrep|fgrep|awk|sed) ;;
    *) return 1 ;;
  esac
  # La salida va a un archivo: no imprime nada. Cubre `cat > .env.test <<EOF`.
  if printf '%s' "$seg" | grep -Eq '(^|[^0-9&>])>>?[[:space:]]*[^&[:space:]>]' \
     && ! printf '%s' "$seg" | grep -Eq '>>?[[:space:]]*/dev/(stdout|stderr|tty|fd/)'; then
    return 1
  fi
  case "$base" in
    grep|egrep|fgrep|awk|sed)
      # El primer argumento que no es opción es el patrón o el programa, no un archivo: se salta.
      # Con -e/-f el patrón va en la opción y no hay posicional que saltar.
      local rest="" t skip=1
      set -f
      for t in ${seg#"$w"}; do
        case "$t" in
          -e|-f|--regexp*|--file*|--expression*) skip=0 ;;
          -*)
            # Formas que no imprimen contenido: grep -c/-q/-l/-L y sed -i.
            case "$base" in
              grep|egrep|fgrep)
                case "$t" in --count|--quiet|--silent|--files-with-matches|--files-without-match) set +f; return 1 ;; esac
                if printf '%s' "$t" | grep -Eq '^-[A-Za-z]*[cqlL][A-Za-z]*$'; then set +f; return 1; fi ;;
              sed)
                case "$t" in -i*|--in-place*) set +f; return 1 ;; esac
                if printf '%s' "$t" | grep -Eq '^-[A-Za-z]*i'; then set +f; return 1; fi ;;
            esac ;;
          *) if [ "$skip" = 1 ]; then skip=0; continue; fi; rest="$rest $t" ;;
        esac
      done
      set +f
      if _is_sensitive_env_path "$rest"; then BAD_SEG="$seg"; return 0; fi
      return 1 ;;
  esac
  if _is_sensitive_env_path "${seg#"$w"}"; then BAD_SEG="$seg"; return 0; fi
  return 1
}

# Quita el cuerpo de los heredocs (<<X / <<'X' / <<-"X" … X): es texto, no comandos.
_strip_heredocs() {
  awk '
    d != "" { t = $0; if (strip) sub(/^\t+/, "", t); if (t == d) d = ""; next }
    { print; l = $0; gsub(/<<</, "   ", l)
      if (match(l, /<<-?[ \t]*["\047]?[A-Za-z_][A-Za-z0-9_]*["\047]?/)) {
        h = substr(l, RSTART, RLENGTH); strip = (h ~ /^<<-/)
        gsub(/^<<-?[ \t]*|["\047]/, "", h); d = h
      }
    }'
}

_cmd_dumps_env() {
  local seg
  while IFS= read -r seg; do
    if _segment_dumps_env "$seg"; then
      # Archivo versionado por git: no es secreto. Solo si el comando no cambia de carpeta.
      if ! printf '%s' "$cmd" | grep -Eq '(^|[;&|(]|[[:space:]])cd[[:space:]]' && _env_paths_tracked "$seg" "$cwd"; then continue; fi
      return 0
    fi
  done < <(printf '%s\n' "$cmd" | _strip_heredocs | tr ';|&()`\n' '\n\n\n\n\n\n\n')
  return 1
}

_block() {
  cat >&2 <<MSG
BLOCKED: $1
Sin exponer valores: bash "${PROBE}" .env [VAR…]  (nombres y fingerprints: set/len/sha256_8).
Usar un valor sin imprimirlo: (set -a; . ./.env; set +a; psql "\$DATABASE_URL" …). Saber si existe: echo \${VAR:+definida}.
Permitido: cat .env.example, grep -c/-q/-l, sed -i, salida a archivo, archivos .env versionados en git.
MSG
  exit 2
}

# ============================ Matcher: Read ============================
if [ -n "$file_path" ]; then
  if _is_sensitive_env_path "$file_path"; then
    if _env_paths_tracked "$file_path" "/"; then exit 0; fi
    _block "Read de ${file_path} leería secretos en plaintext."
  fi
  exit 0
fi

# ============================ Matcher: Bash ============================
[ -z "$cmd" ] && exit 0

# (1) Verbo de volcado con un .env sensible como argumento, por segmento.
if _cmd_dumps_env; then
  _block "dump de un archivo .env en:  $(printf '%s' "$BAD_SEG" | cut -c1-120)"
fi

# (2) printenv y env sin asignaciones, solo en posición de comando y fuera de heredocs.
scmd="$(printf '%s\n' "$cmd" | _strip_heredocs)"
# Contar o probar en silencio no imprime valores: env | grep -c/-q, env | wc.
scmd="$(printf '%s\n' "$scmd" | sed -E 's/env[[:space:]]*\|[[:space:]]*(grep[[:space:]]+-[A-Za-z]*[cq][A-Za-z]*[[:space:]]|wc([[:space:]]|$))/true \1/g')"
# Posición de comando: inicio de línea, tras ; & ( ` || o comilla (bash -c '…', ssh host "…"),
# con prefijos sudo/command/exec o `docker|podman|kubectl exec <contenedor>`.
POS="(^|[;&(\`'\"]|\\|\\|)[[:space:]]*((sudo|command|exec)[[:space:]]+|(docker|podman|kubectl)[[:space:]]+exec[[:space:]]+([^;|&]*[[:space:]])?)?"
if printf '%s\n' "$scmd" | grep -Eq "${POS}printenv([[:space:]]|\$|[|;&)'\"])"; then
  _block "printenv vuelca variables del entorno."
fi
if printf '%s\n' "$scmd" | grep -Eq "${POS}env[[:space:]]*(\$|[;)'\"]|&&|[[:space:]]\\||\\|[[:space:]])"; then
  _block "env sin asignaciones vuelca el entorno."
fi
# `env|cmd` pegado: se bloquea salvo dentro de paréntesis o comillas, donde es una alternancia de regex.
if printf '%s\n' "$scmd" | grep -Eq "(^|[;&\`]|\\|\\|)[[:space:]]*((sudo|command|exec)[[:space:]]+)?env\\|"; then
  _block "env sin asignaciones vuelca el entorno."
fi

exit 0
