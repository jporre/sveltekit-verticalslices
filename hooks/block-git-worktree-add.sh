#!/usr/bin/env bash
# PreToolUse hook (matcher: Bash) — block direct `git worktree add` calls.
#
# Worktrees MUST be created via b1-add-worktree/setup-worktree.sh, which:
#   - places the worktree under <parent>/worktrees/<slug>/
#   - .env* symlinks from the parent (created by the link-worktree-env.sh PostToolUse hook)
#   - picks a free dev port and writes dev.sh
#   - runs pnpm install
#
# Allowed without setup-worktree.sh:
#   - a temporary worktree: literal path under /tmp and no new branch (-b/-B). It is used to
#     read or review another branch and needs no .env, port or install.
#   - the three words inside a heredoc body (issue text, notes): that is text, not a command.
#
# The matcher in hooks.json already restricts this to Bash tool calls. setup-worktree.sh's own
# internal `git worktree add` runs in a subprocess invisible to PreToolUse.
set -euo pipefail

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

input="$(cat)"
# Fast exit: nothing to check without these two words.
case "$input" in *worktree*add*) ;; *) exit 0 ;; esac

if command -v jq >/dev/null 2>&1; then
  cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""' 2>/dev/null || true)"
elif command -v python3 >/dev/null 2>&1; then
  cmd="$(printf '%s' "$input" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("command",""))' 2>/dev/null || true)"
else
  cmd="$input"
fi

# A heredoc body (<<X … X) is text, not commands.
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
scmd="$(printf '%s\n' "$cmd" | _strip_heredocs)"

if printf '%s\n' "$scmd" | grep -Eq '(^|[^[:alnum:]_/-])git[[:space:]]+worktree[[:space:]]+add'; then
  if printf '%s' "$cmd" | grep -q 'setup-worktree\.sh'; then
    exit 0
  fi
  # Temporary worktree: every occurrence has a literal path under /tmp and no -b/-B.
  temporal=1
  while IFS= read -r occ; do
    [ -z "$occ" ] && continue
    if printf '%s' "$occ" | grep -Eq "[[:space:]][\"']?(/private)?/tmp/" && ! printf '%s' "$occ" | grep -Eq '[[:space:]]-[bB]([[:space:]]|$)'; then
      continue
    fi
    temporal=0
  done < <(printf '%s\n' "$scmd" | grep -Eo 'git[[:space:]]+worktree[[:space:]]+add[^;|&]*' || true)
  [ "$temporal" = 1 ] && exit 0
  cat >&2 <<MSG
BLOCKED: direct \`git worktree add\` is not allowed for a working branch.
Use:  bash "${PLUGIN_ROOT}/skills/b1-add-worktree/scripts/setup-worktree.sh" "<branch>" --headless
It adds the .env* symlinks, a free dev port and the dependencies.
Allowed directly: a temporary worktree under /tmp without -b (read or review another branch).
MSG
  exit 2
fi

exit 0
