#!/bin/sh
# mem-inject.sh — Hook: put the project memory file into the agent's context (POSIX sh + jq)
# Usage: mem-inject.sh claude | agy-start | agy-invoke      (hook JSON on stdin)
set -eu

usage() {
    cat <<'EOF'
Usage: mem-inject.sh claude       Claude Code SessionStart hook (every source: startup,
                                  resume, clear, compact). Subagents get no SessionStart.
       mem-inject.sh agy-start    Antigravity SessionStart hook.
       mem-inject.sh agy-invoke   Antigravity PreInvocation hook: injects again once after
                                  each compaction (a new CHECKPOINT step in the transcript).

Reads the hook JSON on stdin, finds <root>/<meta>/memory/MEMORY.md by walking up from the
workspace (meta = $AI_META_DIR, default ".ai", else "vic"), and prints the harness's
injection JSON. When the file is over budget ($MEM_MAX_LINES lines / $MEM_MAX_BYTES bytes,
default 120 / 12000) the injected text ends with a consolidation notice.
Antigravity subagent sessions (agentId, parentConversationId, subagentType, isSubagent
fields) get nothing. Any error fails open: Claude gets no output, Antigravity gets {}.
EOF
}

MODE="${1:-}"
case "$MODE" in
    -h|--help) usage; exit 0 ;;
    claude|agy-start|agy-invoke) ;;
    *) usage >&2; exit 2 ;;
esac

# Fail open: never break the harness lifecycle.
quiet() { case "$MODE" in claude) ;; *) printf '{}\n' ;; esac; exit 0; }
command -v jq >/dev/null 2>&1 || quiet
IN=$(cat 2>/dev/null || true)
[ -n "$IN" ] || quiet
q() { printf '%s' "$IN" | jq -r "$1" 2>/dev/null || true; }

case "$MODE" in
    claude) START=$(q '.cwd // ""') ;;
    *)
        [ "$(q '[.agentId, .agent_id, .parentConversationId, .parent_conversation_id, .subagentType, .subagent_type]
                | map(select(type == "string" and . != "")) | length')" = "0" ] || quiet
        [ "$(q '[.isSubagent, .is_subagent, .subagent] | map(select(. == true)) | length')" = "0" ] || quiet
        START=$(q '.workspacePaths[0] // .cwd // ""')
        ;;
esac
[ -n "$START" ] && [ -d "$START" ] || quiet

FILE=""
d=$(cd "$START" && pwd)
while :; do
    for m in "${AI_META_DIR:-.ai}" vic; do
        if [ -s "$d/$m/memory/MEMORY.md" ]; then FILE="$d/$m/memory/MEMORY.md"; break 2; fi
    done
    [ "$d" = "/" ] && break
    d=$(dirname "$d")
done
[ -n "$FILE" ] || quiet

# Antigravity: inject on PreInvocation only when a compaction happened since the last injection.
if [ "$MODE" != claude ]; then
    TP=$(q '.transcriptPath // ""')
    ART=$(q '.artifactDirectoryPath // ""')
    [ -n "$TP" ] && [ -f "$TP" ] || TP="$ART/.system_generated/logs/transcript_full.jsonl"
    LAST=0
    if [ -f "$TP" ]; then
        LAST=$(grep -F '"CHECKPOINT"' "$TP" 2>/dev/null | jq -s '[.[] | select(.type == "CHECKPOINT") | .step_index] | max // 0' 2>/dev/null || echo 0)
    fi
    STATE=""
    [ -n "$ART" ] && STATE="$ART/scratch/.project-memory-checkpoint"
    if [ "$MODE" = agy-invoke ]; then
        [ -n "$STATE" ] || quiet
        SEEN=$(cat "$STATE" 2>/dev/null || echo 0)
        [ "$LAST" -gt "$SEEN" ] 2>/dev/null || quiet
    fi
    if [ -n "$STATE" ]; then
        mkdir -p "$(dirname "$STATE")" 2>/dev/null && printf '%s\n' "$LAST" > "$STATE" 2>/dev/null || true
    fi
fi

LINES=$(wc -l < "$FILE" | tr -d ' ')
BYTES=$(wc -c < "$FILE" | tr -d ' ')
MAXL="${MEM_MAX_LINES:-120}"
MAXB="${MEM_MAX_BYTES:-12000}"
NOTE=""
if [ "$LINES" -gt "$MAXL" ] || [ "$BYTES" -gt "$MAXB" ]; then
    NOTE="
[memory over budget: $LINES lines / $BYTES bytes > $MAXL / $MAXB. Consolidate before other work: skill project-memory, Consolidate.]"
fi
TEXT="PROJECT MEMORY $FILE (skill project-memory: obey these entries; add entries by its rules)
$(cat "$FILE")$NOTE"

case "$MODE" in
    claude)
        jq -n --arg t "$TEXT" '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $t}}' ;;
    *)
        jq -n --arg t "$TEXT" '{injectSteps: [{systemMessage: {systemMessage: $t}}]}' ;;
esac
