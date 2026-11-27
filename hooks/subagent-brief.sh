#!/bin/sh
# subagent-brief.sh — SubagentStart hook injecting concise universal WORKER CONTRACT (POSIX sh)
# Config env:
#   AI_SKILLS_SOURCE_NOTE — optional note naming where editable skill source lives
set -eu

cat >/dev/null 2>&1 || true
SRC_NOTE="${AI_SKILLS_SOURCE_NOTE:-}"
EXTRA=""
[ -n "$SRC_NOTE" ] && EXTRA=" Source note: $SRC_NOTE"

printf '{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"WORKER CONTRACT: work strictly inside assigned files/workspace; ZERO jj/git commands; foreground builds one at a time under timeout <=120s; capture output to file then echo EXIT=$? (never after pipe); kill only by captured $! PID (never pkill -f); stop after 2 failed tries on same approach (max 3 total) or at time cap; return <=25-line REPORT with verbatim oracle/mutant/restore-SHA evidence.%s"}}\n' "$EXTRA"
exit 0
