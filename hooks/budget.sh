#!/bin/sh
# budget.sh — Context & subscription quota warning hook (POSIX sh, parameterized)
# Config env:
#   AI_CONTEXT_WINDOW — model context window in tokens (default: 200000)
#   AI_BUDGET_STATE   — optional JSON state file (default: $HOME/.headroom/subscription_state.json)
set -eu

IN=$(cat 2>/dev/null || true)
command -v jq >/dev/null 2>&1 || exit 0

STATE="${AI_BUDGET_STATE:-$HOME/.headroom/subscription_state.json}"
[ -f "$STATE" ] || exit 0

UTIL7=$(jq -r '.seven_day_utilization // 0' "$STATE" 2>/dev/null || echo 0)
if awk -v u="$UTIL7" 'BEGIN { exit (u >= 95 ? 0 : 1) }'; then
    printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"BUDGET WARNING: 7-day subscription utilization at %s%% (>=95%%). Prioritize fast/cheap tiers and wrap up cleanly."}}\n' "$UTIL7"
fi
exit 0
