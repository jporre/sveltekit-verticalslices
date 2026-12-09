#!/usr/bin/env bash
# env-check.sh — valida el entorno antes de crear un worktree o arrancar una tarea.
# Emite una línea por check:
#   B_ENV name=<check> status=ok|fail|warn hint=<acción>
# Sale 19 solo si algún check es fail. Nunca imprime valores de .env: del DB solo host y puerto.
#
# Variables:
#   B_ENV_CHECKS               checks a correr, separados por coma (default "bin,mcp,gh,db,codegraph")
#   B_ENV_SKIP_MCP             1 = saltar el check MCP
#   B_ENV_REQUIRED_MCP         servers MCP cuyo estado caído o sin auth es fail (default "svelte")
#   B_ENV_MCP_CACHE_SECS       vida del cache de `claude mcp list` (default 3600)
#   B_ENV_CODEGRAPH_STALE_DAYS días tras los que la db de codegraph se reporta vieja (default 7)
set -uo pipefail

checks="${B_ENV_CHECKS:-bin,mcp,gh,db,codegraph}"
fail=0
want() { case ",$checks," in *",$1,"*) return 0 ;; *) return 1 ;; esac; }
age_secs() {
  local m
  m="$(stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null || echo 0)"
  case "$m" in ''|*[!0-9]*) m=0 ;; esac
  echo $(( $(date +%s) - m ))
}

if want bin; then
  for b in node pnpm git gh jq python3 lsof; do
    if command -v "$b" >/dev/null 2>&1; then echo "B_ENV name=bin:$b status=ok hint=-"
    else echo "B_ENV name=bin:$b status=fail hint=falta en PATH; instalar $b"; fail=1; fi
  done
  if command -v nc >/dev/null 2>&1; then echo "B_ENV name=bin:nc status=ok hint=-"
  else echo "B_ENV name=bin:nc status=warn hint=opcional; instalar nc si se usa"; fi
fi

if want mcp; then
  if [ "${B_ENV_SKIP_MCP:-0}" = 1 ]; then
    echo "B_ENV name=mcp status=warn hint=skip (B_ENV_SKIP_MCP=1)"
  elif ! command -v claude >/dev/null 2>&1; then
    echo "B_ENV name=mcp status=warn hint=claude CLI ausente; no se pudo listar MCP"
  else
    # `claude mcp list` tarda unos 10 s: se cachea.
    cache="${TMPDIR:-/tmp}/b-pipeline-env-mcp.txt"
    if [ ! -f "$cache" ] || [ "$(age_secs "$cache")" -gt "${B_ENV_MCP_CACHE_SECS:-3600}" ]; then
      claude mcp list > "$cache" 2>&1 || true
    fi
    required="${B_ENV_REQUIRED_MCP:-svelte}"
    for srv in $required; do
      line="$(grep -iE "(^|[[:space:]])${srv}[: ]" "$cache" 2>/dev/null | head -1)"
      if [ -z "$line" ]; then
        echo "B_ENV name=mcp:$srv status=warn hint=server requerido no aparece en 'claude mcp list'"
      elif printf '%s' "$line" | grep -qiE 'fail|not connected|needs? auth|authenticat|✗|✘'; then
        echo "B_ENV name=mcp:$srv status=fail hint=reconectar/autenticar server MCP '$srv'"
        fail=1; rm -f "$cache"
      else
        echo "B_ENV name=mcp:$srv status=ok hint=-"
      fi
    done
    if grep -iE 'fail|not connected|needs? auth|✗|✘' "$cache" 2>/dev/null \
      | grep -viE "($(printf '%s' "$required" | tr ' ' '|'))" >/dev/null; then
      echo "B_ENV name=mcp:otros status=warn hint=servers no-requeridos con problemas (informativo)"
    fi
  fi
fi

if want gh; then
  if login="$(gh api user -q .login 2>/dev/null)" && [ -n "$login" ]; then
    echo "B_ENV name=gh-token status=ok hint=autenticado como $login"
  else
    echo "B_ENV name=gh-token status=fail hint=gh auth login (token inválido/ausente)"; fail=1
  fi
fi

if want db; then
  if [ -z "${DATABASE_URL:-}" ]; then
    echo "B_ENV name=db status=warn hint=DATABASE_URL no seteada; skip check DB"
  else
    hp="$(python3 -c 'import os
from urllib.parse import urlparse
try:
    u = urlparse(os.environ["DATABASE_URL"])
    if u.hostname:
        print(u.hostname, u.port or 5432)
except Exception:
    pass' 2>/dev/null)"
    if [ -z "$hp" ]; then
      echo "B_ENV name=db status=warn hint=DATABASE_URL sin host parseable; skip"
    elif ! command -v nc >/dev/null 2>&1; then
      echo "B_ENV name=db status=warn hint=nc ausente; no se pudo probar ${hp% *}:${hp#* }"
    elif nc -z -w3 "${hp% *}" "${hp#* }" >/dev/null 2>&1; then
      echo "B_ENV name=db status=ok hint=tcp ${hp% *}:${hp#* } alcanzable"
    else
      echo "B_ENV name=db status=fail hint=sin TCP a ${hp% *}:${hp#* } (DB caída/red)"; fail=1
    fi
  fi
fi

if want codegraph; then
  cg="$(git rev-parse --show-toplevel 2>/dev/null || pwd)/.codegraph"
  if [ ! -d "$cg" ]; then
    echo "B_ENV name=codegraph status=ok hint=sin .codegraph (opcional)"
  else
    dbf="$(find "$cg" -maxdepth 2 -name '*.db' -type f 2>/dev/null | head -1)"
    if [ -z "$dbf" ]; then
      echo "B_ENV name=codegraph status=warn hint=.codegraph sin db; init pendiente (informativo)"
    else
      days=$(( $(age_secs "$dbf") / 86400 ))
      if [ "$days" -gt "${B_ENV_CODEGRAPH_STALE_DAYS:-7}" ]; then
        echo "B_ENV name=codegraph status=warn hint=db vieja (${days}d); correr codegraph update (informativo)"
      else
        echo "B_ENV name=codegraph status=ok hint=db fresca (${days}d)"
      fi
    fi
  fi
fi

if [ "$fail" -ne 0 ]; then
  echo "env-check: uno o más checks FAIL — abortando antes de gastar la sesión" >&2
  exit 19
fi
