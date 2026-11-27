#!/bin/sh
# frontmatter-guard.sh — Block automated mutations to YAML frontmatter in SKILL.md / agent .md files (POSIX sh)
# Usage: frontmatter-guard.sh --base <git-or-jj-rev> [--repo <dir>]
set -eu

REPO="."
BASE=""

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help)
            cat <<'EOF'
Usage: frontmatter-guard.sh [--repo <dir>] [--base <rev>]

Inspects current working-copy diffs for any SKILL.md or agents/*.md file.
Exits 1 if ANY changed line falls inside the YAML frontmatter block (lines between
the opening `---` and closing `---`) — preventing automated prompt-injection writebacks.
EOF
            exit 0
            ;;
        --repo) REPO="$2"; shift 2 ;;
        --base) BASE="$2"; shift 2 ;;
        *) echo "frontmatter-guard: unknown arg: $1" >&2; exit 2 ;;
    esac
done

DIFF_TXT=""
if [ -d "$REPO/.jj" ]; then
    if [ -n "$BASE" ]; then
        DIFF_TXT=$(jj -R "$REPO" diff --git --from "$BASE" --to @ 2>/dev/null || true)
    else
        DIFF_TXT=$(jj -R "$REPO" diff --git 2>/dev/null || true)
    fi
elif [ -d "$REPO/.git" ] || [ -f "$REPO/.git" ]; then
    DIFF_TXT=$(git -C "$REPO" diff -U0 ${BASE:+"$BASE"} 2>/dev/null || true)
else
    echo "FAIL: no .jj or .git repo at $REPO" >&2
    exit 2
fi

if [ -z "$DIFF_TXT" ]; then
    echo "FRONTMATTER-GUARD: PASS (empty diff)"
    exit 0
fi

printf '%s\n' "$DIFF_TXT" | awk -v repo="$REPO" '
BEGIN { cur = ""; fm_end = 0; fails = 0 }
/^\+\+\+ b\// {
    cur = substr($0, 7)
    fm_end = 0
    if (cur ~ /(SKILL\.md$|^agents\/.*\.md$)/) {
        path = repo "/" cur
        ln = 0; seen = 0
        while ((getline line < path) > 0) {
            ln++
            if (line == "---") {
                seen++
                if (seen == 2) { fm_end = ln; break }
            }
            if (ln > 30) break
        }
        close(path)
    }
    next
}
/^@@ / && fm_end > 0 {
    # Extract +start[,count]
    if (match($0, /\+[0-9]+/)) {
        start = substr($0, RSTART + 1, RLENGTH - 1) + 0
        if (start <= fm_end) {
            printf "FAIL: frontmatter modified in %s (hunk at L%d <= frontmatter end L%d — requires explicit human review)\n", cur, start, fm_end > "/dev/stderr"
            fails++
        }
    }
}
END {
    if (fails > 0) {
        printf "FRONTMATTER-GUARD: FAIL (%d frontmatter edit(s) blocked)\n", fails > "/dev/stderr"
        exit 1
    }
    print "FRONTMATTER-GUARD: PASS (zero frontmatter edits)"
    exit 0
}
'
