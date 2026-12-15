#!/bin/sh
# mem-consolidate-check.sh — Mechanical critic for a memory consolidation: BEFORE vs AFTER (POSIX sh)
# Usage: mem-consolidate-check.sh [--repo <dir>] <before.md> <after.md>
set -eu

usage() {
    cat <<'EOF'
Usage: mem-consolidate-check.sh [--repo <dir>] <before.md> <after.md>

Run it after a consolidation, with a copy of the memory file taken before it started.
  C1 no P0 loss      every P0 entry of BEFORE is in AFTER, byte for byte
  C2 format + C5 budget   mem-check.sh passes on AFTER
  C3 no fabrication  every Constraints/Active entry of AFTER was in BEFORE; a new Lessons entry
                     cites only src pointers that BEFORE (or the archive) already cited
  C4 no silent loss  every P1 entry of BEFORE missing from AFTER is in an archive file
                     (<meta>/memory/archive/*.md); only P2 entries may be dropped
Exit 0 on PASS, 1 on FAIL.
EOF
}

REPO="."
while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --repo) REPO="$2"; shift 2 ;;
        -*) echo "mem-consolidate-check: unknown arg: $1" >&2; exit 2 ;;
        *) break ;;
    esac
done
[ $# -eq 2 ] || { usage >&2; exit 2; }
BEFORE="$1"
AFTER="$2"
[ -f "$BEFORE" ] && [ -f "$AFTER" ] || { echo "mem-consolidate-check: missing input file" >&2; exit 2; }

META="${AI_META_DIR:-.ai}"
[ -d "$REPO/$META" ] || { [ -d "$REPO/vic" ] && META="vic"; }
ARCH="$REPO/$META/memory/archive"
HERE=$(cd "$(dirname "$0")" && pwd)

FAILS=0
fail() { printf 'FAIL: %s\n' "$1" >&2; FAILS=$((FAILS + 1)); }

# Archived entries, one per line (empty when no archive exists yet).
ARCHIVED=$(cat "$ARCH"/*.md 2>/dev/null | grep '^- ' || true)

# C1: P0 entries survive unchanged.
grep '^- \[[^]]*\] \[P0|' "$BEFORE" | while IFS= read -r e; do
    grep -Fxq -- "$e" "$AFTER" || printf 'C1\t%s\n' "$e"
done > "$AFTER.c1" || true

# C3 + C4 need the section of each AFTER entry and the src pointers of BEFORE.
BEFORE_SRC=$( { cat "$BEFORE"; printf '%s\n' "$ARCHIVED"; } | sed -n 's/.* src: //p' | tr ',' '\n' | sed 's/^ *//')
awk '/^## / { sec = substr($0, 4); next } /^- / { print sec "\t" $0 }' "$AFTER" | while IFS='	' read -r sec e; do
    case "$sec" in
        Constraints|Active)
            grep -Fxq -- "$e" "$BEFORE" || printf 'C3\t%s\n' "$e" ;;
        Lessons)
            grep -Fxq -- "$e" "$BEFORE" && continue
            printf '%s\n' "$e" | sed 's/.* src: //' | tr ',' '\n' | sed 's/^ *//' | while IFS= read -r p; do
                printf '%s\n' "$BEFORE_SRC" | grep -Fxq -- "$p" || printf 'C3\tnew evidence %s in: %s\n' "$p" "$e"
            done ;;
    esac
done > "$AFTER.c3" || true

grep '^- \[[^]]*\] \[P1|' "$BEFORE" | while IFS= read -r e; do
    grep -Fxq -- "$e" "$AFTER" && continue
    printf '%s\n' "$ARCHIVED" | grep -Fxq -- "$e" || printf 'C4\t%s\n' "$e"
done > "$AFTER.c4" || true

for c in c1 c3 c4; do
    while IFS='	' read -r tag msg; do
        case "$tag" in
            C1) fail "C1 P0 entry lost or changed: $msg" ;;
            C3) fail "C3 entry not in BEFORE (fabricated or rewritten): $msg" ;;
            C4) fail "C4 P1 entry dropped without archive copy: $msg" ;;
        esac
    done < "$AFTER.$c"
    rm -f "$AFTER.$c"
done

"$HERE/mem-check.sh" --repo "$REPO" --file "$AFTER" >/dev/null || fail "C2/C5 mem-check failed on AFTER (run mem-check.sh --file $AFTER)"

if [ "$FAILS" -gt 0 ]; then
    printf 'CONSOLIDATE-CHECK: FAIL (%d error(s))\n' "$FAILS" >&2
    exit 1
fi
printf 'CONSOLIDATE-CHECK: PASS (C1-C5) %s -> %s lines\n' "$(wc -l < "$BEFORE" | tr -d ' ')" "$(wc -l < "$AFTER" | tr -d ' ')"
