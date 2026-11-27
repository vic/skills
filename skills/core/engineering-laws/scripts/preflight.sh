#!/bin/sh
# preflight.sh — Project-agnostic session-start & pre-edit health check (POSIX sh)
# Usage: preflight.sh [--repo <dir>] [--meta-dir <dir>]
set -eu

REPO="."
META_DIR="${AI_META_DIR:-.ai}"

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help)
            cat <<'EOF'
Usage: preflight.sh [--repo <dir>] [--meta-dir <dir>]

Runs deterministic session-start orientation and health checks:
  1. Checks VCS health (jj divergent()/conflicts()/workspaces or git status)
  2. Lists recent commits
  3. Checks <repo>/<meta-dir>/HANDOFF.md freshness and 25-line budget (default AI_META_DIR=.ai)
  4. Reports active evidence-gate.conf tickets if present
EOF
            exit 0
            ;;
        --repo) REPO="$2"; shift 2 ;;
        --meta-dir) META_DIR="$2"; shift 2 ;;
        *) echo "preflight: unknown arg: $1" >&2; exit 2 ;;
    esac
done

# Auto-detect common meta dir if default .ai absent
if [ ! -d "$REPO/$META_DIR" ] && [ -d "$REPO/.ai" ]; then
    META_DIR=".ai"
fi

echo "=== 1. VCS HEALTH ($REPO) ==="
if [ -d "$REPO/.jj" ]; then
    DIV=$(jj -R "$REPO" log --no-graph -r 'divergent() | conflicts()' -T 'change_id.short() ++ " " ++ commit_id.short() ++ "\n"' 2>/dev/null || true)
    if [ -n "$DIV" ]; then
        echo "WARN: jj divergent()/conflicts() NON-EMPTY:"
        printf '%s\n' "$DIV"
    else
        echo "OK: jj divergent()/conflicts() empty"
    fi
    jj -R "$REPO" st 2>/dev/null || true
    echo "--- workspaces ---"
    jj -R "$REPO" workspace list 2>/dev/null || true
    echo "=== 2. RECENT COMMITS ==="
    jj -R "$REPO" log -r 'ancestors(@,10)' --name-only --no-pager 2>/dev/null | head -n 35 || true
elif [ -d "$REPO/.git" ] || [ -f "$REPO/.git" ]; then
    git -C "$REPO" status --short 2>/dev/null || true
    git -C "$REPO" log -n 10 --oneline 2>/dev/null || true
else
    echo "NOTE: no .jj or .git repository detected at $REPO"
fi

echo "=== 3. HANDOFF CHECK ($REPO/$META_DIR/HANDOFF.md) ==="
H="$REPO/$META_DIR/HANDOFF.md"
if [ -f "$H" ]; then
    LINES=$(wc -l < "$H" | tr -d ' ')
    MTIME=$(stat -c '%Y' "$H" 2>/dev/null || echo 0)
    NOW=$(date +%s)
    AGE_MIN=$(( (NOW - MTIME) / 60 ))
    echo "HANDOFF: $H (lines=$LINES, age=${AGE_MIN}m)"
    [ "$LINES" -gt 25 ] && echo "WARN: HANDOFF.md exceeds 25-line budget ($LINES lines)"
else
    echo "NOTE: no $H"
fi

echo "=== 4. EVIDENCE GATE ==="
if [ -f "$REPO/$META_DIR/evidence-gate.conf" ]; then
    echo "ACTIVE: $REPO/$META_DIR/evidence-gate.conf"
    if [ -d "$REPO/$META_DIR/evidence" ]; then
        for t in "$REPO/$META_DIR/evidence"/*.md; do
            [ -f "$t" ] || continue
            V=$(sed -n 's/^verdict:[[:space:]]*//p' "$t" | head -n 1)
            echo "  ticket: $(basename "$t") verdict=${V:-MISSING}"
        done
    fi
else
    echo "inactive (no $REPO/$META_DIR/evidence-gate.conf)"
fi
