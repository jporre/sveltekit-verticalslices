#!/usr/bin/env bash
# Vectores de hooks/block-git-worktree-add.sh. Uso: bash hooks/tests/block-git-worktree-add.test.sh
# Sale con 1 si algún vector no da el exit code esperado (0 = permite, 2 = bloquea).
# Los primeros casos son comandos reales bloqueados en sesiones, con rutas anonimizadas.
set -u
HOOK="${HOOK:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/hooks/block-git-worktree-add.sh}"
fail=0
check() { # <esperado> <comando>
  local want="$1" val="$2" got
  jq -cn --arg c "$val" '{tool_name:"Bash",tool_input:{command:$c}}' | bash "$HOOK" >/dev/null 2>&1; got=$?
  if [ "$got" = "$want" ]; then
    echo "ok    $val" | head -1
  else
    echo "FAIL  $val  (esperado $want, obtuvo $got)"; fail=1
  fi
}

echo "== deben BLOQUEAR (exit 2): rama de trabajo fuera de setup-worktree.sh"
check 2 'git worktree add -q -b fix/tooltip ../worktrees/tooltip master && cd ../worktrees/tooltip && pnpm install --frozen-lockfile'
check 2 'W=~/.herdr/worktrees/app/f1-envio && git worktree add -q "$W" -b f1/envio origin/main 2>&1 | tail -3'
check 2 'WT=/home/u/app/worktrees && for n in 633 637; do git worktree add -q -B "pr-$n" "$WT/pr-$n" "origin/pr-$n"; done'
check 2 'W=../worktrees/tren; git worktree add -q --detach $W origin/master && cd $W'
check 2 'git worktree add --detach .claude/worktrees/integracion origin/master >/dev/null 2>&1 && cd .claude/worktrees/integracion'
check 2 'W=/home/u/.claude/jobs/x/tmp/app-otel; git worktree add -q -b feat/otel "$W" origin/main && cd "$W"'
check 2 'WT=/home/u/app-release && git worktree add --detach "$WT" origin/master 2>&1 | tail -1 && cd "$WT"'
check 2 'git worktree add -q --detach .claude/worktrees/orq-6.1 origin/tarea/6.1 && cd .claude/worktrees/orq-6.1'
check 2 'git fetch origin --quiet && git worktree add -q -b tarea/alcance /tmp/app-alcance origin/main && cd /tmp/app-alcance'
check 2 'git worktree add .claude/worktrees/e7-lote-1 -b e7/lote-1 origin/main 2>&1 | tail -2'
check 2 'WT=/home/u/app-wt-sherpa && git worktree add -q "$WT" -b feat/sherpa origin/master && cd "$WT"'
check 2 'git worktree add -q ../worktrees/integracion-pr origin/feat/654 2>&1 | tail -1; cd ../worktrees/integracion-pr'
check 2 $'cat > "$H" <<\'HOOK\'\n# al crear un worktree (git worktree add)\nHOOK\ncd /home/u/app && git worktree add -q -b tmp-hook-test /tmp/wt-hook-test HEAD'
check 2 'git worktree add -q -b fix/x ../worktrees/x master'
check 2 'git worktree add -b feat/y /tmp/y origin/main'
check 2 'git worktree add --detach .claude/worktrees/rev origin/x'
check 2 'git worktree add ../wt/feat-z feat/z'
check 2 'W=/tmp/z; git worktree add "$W" origin/main'

echo "== deben PERMITIR (exit 0)"
check 0 $'cd ~/wt/destinos; git worktree add -q --detach /tmp/wt-253 HEAD && cd /tmp/wt-253 && git commit -q -m "test"'
check 0 'git worktree add --detach /tmp/rev415-B HEAD -q 2>&1 | tail -2; cd /tmp/rev415-B && git apply ~/r/B.patch'
check 0 'git worktree add --detach /tmp/rev442/main origin/main >/dev/null 2>&1; ls /tmp/rev442/main | head -3'
check 0 'git worktree add --detach /tmp/retfix-kit/wt-k2 HEAD > /dev/null 2>&1 && cd /tmp/retfix-kit/wt-k2'
check 0 'git worktree add -f /tmp/proto-v origin/prototipo/2.2.2 -q 2>&1 | tail -1; cd /tmp/proto-v'
check 0 'cd /tmp/d30 && git worktree add -q /tmp/d30-chk f1/d30-a 2>&1 | tail -1; cd /tmp/d30-chk'
check 0 'git worktree add --detach /tmp/rev HEAD'
check 0 $'cat > h <<\'EOF\'\n# al crear un worktree (git worktree add)\nEOF'
check 0 'git worktree list'
check 0 'bash x/setup-worktree.sh feat/a # usa git worktree add'

[ "$fail" = 0 ] && echo "TODOS OK" || echo "HAY FALLAS"
exit "$fail"
