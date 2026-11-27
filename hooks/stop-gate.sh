#!/bin/sh
# stop-gate.sh — Block session stop once when ctx >= AI_HANDOFF_PCT and HANDOFF.md is stale (POSIX sh)
# Config env:
#   AI_META_DIR       — metadata dir (default: ".ai"; checks "vic" as fallback)
#   AI_CONTEXT_WINDOW — model context window in tokens (default: 200000)
#   AI_HANDOFF_PCT    — context % threshold to enforce fresh HANDOFF (default: 70)
set -eu

IN=$(cat 2>/dev/null || true)
case "$IN" in *'"stop_hook_active":true'*) exit 0 ;; esac

P="${CLAUDE_PROJECT_DIR:-$PWD}"
META="${AI_META_DIR:-.ai}"
[ -d "$P/$META" ] || { [ -d "$P/vic" ] && META="vic" || exit 0; }

TP=$(printf '%s' "$IN" | sed -n 's/.*"transcript_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
[ -n "$TP" ] && [ -f "$TP" ] || exit 0

LIMIT="${AI_CONTEXT_WINDOW:-200000}"
THRESH="${AI_HANDOFF_PCT:-70}"

TOKENS=0
if command -v jq >/dev/null 2>&1; then
    TOKENS=$(tac "$TP" 2>/dev/null | jq -r '
        select(.message.usage != null) |
        ((.message.usage.input_tokens // 0) +
         (.message.usage.cache_creation_input_tokens // 0) +
         (.message.usage.cache_read_input_tokens // 0))' 2>/dev/null | head -n 1 || echo 0)
fi
if [ -z "$TOKENS" ] || [ "$TOKENS" = "0" ]; then
    BYTES=$(stat -c '%s' "$TP" 2>/dev/null || echo 0)
    TOKENS=$((BYTES / 12))
fi

PCT=$((TOKENS * 100 / LIMIT))
[ "$PCT" -lt "$THRESH" ] && exit 0

H="$P/$META/HANDOFF.md"
if [ -f "$H" ]; then
    AGE=$(( $(date +%s) - $(stat -c '%Y' "$H" 2>/dev/null || echo 0) ))
    [ "$AGE" -lt 1800 ] && exit 0
fi

printf '{"decision":"block","reason":"Context ~%s%% and %s/HANDOFF.md is missing or stale (>30m): update HANDOFF.md (<=25 lines: UPDATED/DOING/NEXT-CMD/THEN/OPEN/FILES/BURN) and prepend state.md, then stop."}\n' "$PCT" "$META"
exit 0
