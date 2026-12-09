#!/usr/bin/env bash
# Vectores de hooks/block-env-dump.sh. Uso: bash hooks/tests/block-env-dump.test.sh
# Sale con 1 si algún vector no da el exit code esperado (0 = permite, 2 = bloquea).
set -u
HOOK="${HOOK:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/hooks/block-env-dump.sh}"
fail=0
check() { # <esperado> <bash|read> <comando o path> [cwd]
  local want="$1" kind="$2" val="$3" cwd="${4:-/tmp}" json got
  if [ "$kind" = bash ]; then
    json=$(jq -cn --arg c "$val" --arg d "$cwd" '{tool_name:"Bash",tool_input:{command:$c},cwd:$d}')
  else
    json=$(jq -cn --arg p "$val" '{tool_name:"Read",tool_input:{file_path:$p}}')
  fi
  printf '%s' "$json" | bash "$HOOK" >/dev/null 2>&1; got=$?
  if [ "$got" = "$want" ]; then
    echo "ok    [$kind] $val"
  else
    echo "FAIL  [$kind] $val  (esperado $want, obtuvo $got)"; fail=1
  fi
}

echo "== deben BLOQUEAR (exit 2)"
check 2 bash 'cat .env'
check 2 bash 'grep FOO .env'
check 2 bash 'head -n 3 .env.local'
check 2 bash 'sudo cat /srv/app/.env'
check 2 bash 'echo hola; cat .env'
check 2 bash 'cat ./.env | head -5'
check 2 bash 'echo $(cat .env)'
check 2 bash 'FOO=1 tail .env'
check 2 bash 'pnpm build && awk -F= "{print}" .env.production'
check 2 bash 'printenv'
check 2 bash 'printenv DATABASE_URL'
check 2 bash 'env | grep DB'
check 2 bash 'grep -E "^KEY" .env'
check 2 bash 'sed -n 1,5p .env'
check 2 bash 'grep -e KEY .env.local'
check 2 bash $'cat <<<"x" | head\ncat .env'
check 2 bash $'cat > /tmp/x <<EOF\nhola\nEOF\ncat .env'
check 2 read '/repo/.env'
check 2 read '/repo/.env.production'
check 2 bash 'env'
check 2 bash 'env | sort'
check 2 bash 'env|sort'
check 2 bash "bash -c 'env'"
check 2 bash 'ssh host "docker exec app env | sort"'
check 2 bash 'docker exec app env'
check 2 bash 'podman exec app printenv ORIGIN'
check 2 bash 'kubectl exec pod -- env'
check 2 bash 'false || env'
check 2 bash 'echo $(env)'
check 2 bash 'cd x && env | grep -i coolify'
check 2 bash 'cat .env | grep -c X'
check 2 bash 'grep -c X .env; cat .env'
check 2 bash 'grep KEY .env >&2'
check 2 bash 'grep KEY .env 2>/dev/null'
check 2 bash 'grep -C3 KEY .env'
check 2 bash 'sed -n 1,5p .env > /dev/stdout'
check 2 bash 'grep -i KEY .env'
check 2 bash 'sed -E "s/=.*/=x/" .env'
check 2 bash 'psql "$(grep ^DATABASE_URL .env | cut -d= -f2-)" -c "select 1"'

echo "== deben PERMITIR (exit 0)"
check 0 bash 'cat .env.example'
check 0 bash 'source .env && pnpm dev'
check 0 bash "bash -c 'source .env; psql \"\$DATABASE_URL\" -X -A -c \"select 1\"' | grep -c row"
check 0 bash "bash -c 'source .env; psql \"\$DATABASE_URL\" -c \"select 1\"' | head -3"
check 0 bash 'node -e "console.log(process.env.X)"'
check 0 bash 'grep -rn process.env.DATABASE_URL src/ | head'
check 0 bash 'env VAR=x cmd'
check 0 bash 'sed -n "1,20p" hooks/block-env-dump.sh'
check 0 bash 'cat src/lib/env.ts'
check 0 bash 'git diff -- .env.example'
check 0 bash 'ls -la .env'
check 0 bash 'perl -pi -e "s/x/y/" memory/hook-block-env-dump-bash.md && grep -n env memory/*.md'
check 0 bash 'ls -a | grep -E "^\\.env"'
check 0 bash 'grep -rn "\\.env" src/'
check 0 bash $'gh issue create --body-file - <<\'EOF\'\nel hook bloqueaba grep FOO .env y cat .env\nEOF'
check 0 bash $'cat <<-X\n\tcat .env\n\tX\necho fin'
check 0 read '/repo/.env.example'
check 0 read '/repo/src/lib/env.ts'
check 0 bash 'grep -c DATABASE_URL .env'
check 0 bash 'grep -cE "^DB_HOST" .env 2>/dev/null'
check 0 bash 'grep -q KEY .env && echo si'
check 0 bash 'grep -ln DBPASS .env* privado/.env*'
check 0 bash "sed -i '' 's/a/b/' .env"
check 0 bash 'sed -i "/^APP_IMAGE=/s/0/1/" .env'
check 0 bash $'cat > .env.test <<\'EOF\'\nDB_HOST=x\nEOF'
check 0 bash 'sed -e s/a/b/ /tmp/c/.env > /tmp/n/.env'
check 0 bash 'env | grep -c DATABASE_URL_TEST'
check 0 bash 'env | grep -c "^APP_SESSION" ; ls x'
check 0 bash 'ls -a | grep -i env'
check 0 bash 'ls /tmp/w | grep env'
check 0 bash "grep -nE 'build-arg|secret|env|ARG' scripts/build-push.sh"
check 0 bash $'cat > notas.md <<\'EOF\'\nusar env | sort o printenv para ver el entorno\nEOF'
check 0 bash 'grep -rn "@sveltejs/kit/(env|params)" src | head'

echo "== .env versionado en git (repo temporal, valores falsos)"
repo="$(mktemp -d)"; repo="$(cd "$repo" && pwd -P)"
trap 'rm -rf "$repo"' EXIT
git -C "$repo" init -q
printf 'FAKE_KEY=valor-falso\n' >"$repo/.env.test"
printf 'FAKE_KEY=valor-falso\n' >"$repo/.env"
git -C "$repo" add .env.test && git -C "$repo" -c user.name=t -c user.email=t@t commit -qm init
check 0 bash 'cat .env.test' "$repo"
check 0 read "$repo/.env.test"
check 2 bash 'cat .env' "$repo"
check 2 bash 'cat .env.test .env' "$repo"
check 2 bash "cd $repo && cat .env.test" "$repo"
check 2 read "$repo/.env"

[ "$fail" = 0 ] && echo "TODOS OK" || echo "HAY FALLAS"
exit "$fail"
