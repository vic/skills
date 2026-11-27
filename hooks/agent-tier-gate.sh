#!/bin/sh
# agent-tier-gate.sh — PreToolUse:Agent gate requiring explicit <model>/<effort>: prefix & matching model (POSIX sh)
# Config env:
#   AI_EXEMPT_AGENT_PREFIXES — comma-separated frontmatter-pinned agent prefixes (default: "ai-,vic-")
set -eu

IN=$(cat 2>/dev/null || true)
[ -n "$IN" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

DESC=$(printf '%s' "$IN" | jq -r '.tool_input.description // ""')
MODEL=$(printf '%s' "$IN" | jq -r '.tool_input.model // ""')
SUBTYPE=$(printf '%s' "$IN" | jq -r '.tool_input.subagent_type // ""')

[ "$SUBTYPE" = "fork" ] && exit 0

deny() {
    printf 'agent-tier-gate: %s. Fix: description "<model>/<effort>: <task>" (haiku|sonnet|opus|fable / low|med|medium|high|xhigh|max) and matching explicit model.\n' "$1" >&2
    exit 2
}

if ! printf '%s' "$DESC" | grep -Eq '^(haiku|sonnet|opus|fable)/(low|med|medium|high|xhigh|max):'; then
    deny "description lacks tier prefix ('$DESC')"
fi

PREFIX=$(printf '%s' "$DESC" | cut -d/ -f1)
EXEMPT="${AI_EXEMPT_AGENT_PREFIXES:-ai-,vic-}"
OLD_IFS="$IFS"
IFS=,
for p in $EXEMPT; do
    [ -z "$p" ] && continue
    case "$SUBTYPE" in
        "${p}"*) IFS="$OLD_IFS"; exit 0 ;;
    esac
done
IFS="$OLD_IFS"

[ -n "$MODEL" ] || deny "no explicit model passed for non-pinned agent '$SUBTYPE'"
[ "$MODEL" = "$PREFIX" ] || deny "model '$MODEL' does not match description prefix '$PREFIX'"
exit 0
