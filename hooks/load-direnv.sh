#!/bin/sh
# load-direnv.sh — SessionStart hook snapshotting direnv environment into CLAUDE_ENV_FILE (POSIX sh)
set -eu

cat >/dev/null 2>&1 || true
command -v direnv >/dev/null 2>&1 || exit 0
[ -f ".envrc" ] || exit 0

ENV_FILE="${CLAUDE_ENV_FILE:-$HOME/.claude/direnv-snapshot.sh}"
mkdir -p "$(dirname "$ENV_FILE")"
direnv export bash > "$ENV_FILE" 2>/dev/null || true
exit 0
