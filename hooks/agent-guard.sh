#!/bin/sh
# agent-guard.sh — Deterministic PreToolUse:Bash guardrail hook (POSIX sh, project-agnostic)
# Blocks process-killing footguns, sleep-polling, pipe-masked exits, chained VCS status+mutate,
# unguarded durable-log truncation, and (when --worker or AI_WORKER_MODE=1) VCS mutations & in-place perl/sed.
set -eu

WORKER="${AI_WORKER_MODE:-0}"
CMD=""

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help)
            cat <<'EOF'
Usage: agent-guard.sh [--worker] [--cmd "<command>"]
Reads JSON tool_input.command from stdin (or --cmd). Exits 0 to allow, 2 to deny.
EOF
            exit 0
            ;;
        --worker) WORKER=1; shift ;;
        --cmd) CMD="$2"; shift 2 ;;
        *) shift ;;
    esac
done

if [ -z "$CMD" ]; then
    RAW=$(cat 2>/dev/null || true)
    [ -n "$RAW" ] || exit 0
    if command -v jq >/dev/null 2>&1 && printf '%s' "$RAW" | grep -q '"command"'; then
        CMD=$(printf '%s' "$RAW" | jq -r '.tool_input.command // ""' 2>/dev/null || true)
    else
        CMD="$RAW"
    fi
fi

[ -n "$CMD" ] || exit 0
deny() { printf 'agent-guard: BLOCKED — %s\n' "$1" >&2; exit 2; }

if printf '%s' "$CMD" | grep -Eq '(^|[;&|[:space:]])(pkill[[:space:]]+-f|killall[[:space:]]|pgrep[[:space:]]+-f[^;&]*kill)'; then
    deny "forbidden process kill (pkill -f / killall / pgrep -f); kill only by PID captured via \$!"
fi

if printf '%s' "$CMD" | grep -Eq '(while|until)[[:space:]].*sleep[[:space:]]+[0-9]'; then
    deny "sleep-polling loop detected; use timeouts or reactive wakeups"
fi

if printf '%s' "$CMD" | grep -Eq '\|[^;]*;[[:space:]]*echo[[:space:]]+EXIT=\$\?'; then
    deny "pipe-masked exit code (| ...; echo EXIT=\$?); redirect to a file, then echo EXIT=\$?"
fi

if printf '%s' "$CMD" | grep -Eq '(jj[[:space:]]+st(atus)?|git[[:space:]]+status)[^|]*&&[[:space:]]*(jj|git)[[:space:]]+(new|commit|rebase|squash|restore|checkout|reset|abandon)'; then
    deny "chained VCS status into mutating VCS command; status is a stop-gate"
fi

if printf '%s' "$CMD" | grep -Eq '(^|[^>]>[[:space:]]*)([^[:space:]]*(perf-log\.tsv|state\.md|rulings\.md))([[:space:]]|$)'; then
    if ! printf '%s' "$CMD" | grep -Eq '>>[[:space:]]*[^[:space:]]*(perf-log\.tsv|state\.md|rulings\.md)'; then
        deny "unguarded overwrite (>) of durable ledger/log; write temp file + verify row count && mv"
    fi
fi

if [ "$WORKER" -eq 1 ]; then
    if printf '%s' "$CMD" | grep -Eq '(^|[;&|[:space:]])jj[[:space:]]+(commit|ci|new|rebase|squash|restore|abandon|describe|workspace|bookmark|git[[:space:]]+push)'; then
        deny "state-changing jj command forbidden inside worker agent"
    fi
    if printf '%s' "$CMD" | grep -Eq '(^|[;&|[:space:]])git[[:space:]]+(commit|push|reset|checkout|switch|rebase|merge|cherry-pick|clean|stash|worktree)'; then
        deny "state-changing git command forbidden inside worker agent"
    fi
    if printf '%s' "$CMD" | grep -Eq '(^|[;&|[:space:]])(perl[[:space:]]+-0?[pi]|sed[[:space:]]+-i|truncate[[:space:]])'; then
        deny "in-place perl/sed/truncate forbidden in worker agent; use Edit/Write tools"
    fi
fi

exit 0
