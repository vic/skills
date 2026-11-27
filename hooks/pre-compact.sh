#!/bin/sh
# pre-compact.sh — Block premature auto-compaction below AI_COMPACT_PCT (default 90%) (POSIX sh)
# Config env:
#   AI_CONTEXT_WINDOW — model context window in tokens (default: 200000)
#   AI_COMPACT_PCT    — minimum % before allowing auto-compact (default: 90)
set -eu

IN=$(cat 2>/dev/null || true)
[ -n "$IN" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

TRIGGER=$(printf '%s' "$IN" | jq -r '.trigger // ""')
[ "$TRIGGER" = "auto" ] || exit 0

TP=$(printf '%s' "$IN" | jq -r '.transcript_path // ""')
[ -n "$TP" ] && [ -f "$TP" ] || exit 0

LIMIT="${AI_CONTEXT_WINDOW:-200000}"
FLOOR="${AI_COMPACT_PCT:-90}"

TOKENS=$(tac "$TP" 2>/dev/null | jq -r '
    select(.message.usage != null) |
    ((.message.usage.input_tokens // 0) +
     (.message.usage.cache_creation_input_tokens // 0) +
     (.message.usage.cache_read_input_tokens // 0))' 2>/dev/null | head -n 1 || echo 0)
[ -n "$TOKENS" ] && [ "$TOKENS" -gt 0 ] 2>/dev/null || exit 0

PCT=$((TOKENS * 100 / LIMIT))
if [ "$PCT" -lt "$FLOOR" ]; then
    printf 'pre-compact: blocking auto-compaction at %s%% (< %s%% threshold); prefer clean restart from HANDOFF.md.\n' "$PCT" "$FLOOR" >&2
    exit 2
fi
exit 0
