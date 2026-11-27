#!/bin/sh
# shrink-check.sh — Verify a MINREPRO fails fast (<1s) with the exact target error signature (POSIX sh)
# Usage: shrink-check.sh --cmd "<repro cmd>" --expect-regex "<error signature>" [--max-ms 1000]
set -eu

CMD=""
EXPECT=""
MAX_MS=1000

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help)
            cat <<'EOF'
Usage: shrink-check.sh --cmd "<repro cmd>" --expect-regex "<error signature>" [--max-ms 1000]

Verifies a minimal reproducer:
  1. Exits non-zero (actually reproduces a failure)
  2. Output matches --expect-regex (preserves exact error class across shrinks)
  3. Finishes within --max-ms milliseconds (default 1000 ms)
EOF
            exit 0
            ;;
        --cmd) CMD="$2"; shift 2 ;;
        --expect-regex) EXPECT="$2"; shift 2 ;;
        --max-ms) MAX_MS="$2"; shift 2 ;;
        *) echo "shrink-check: unknown arg: $1" >&2; exit 2 ;;
    esac
done

[ -n "$CMD" ] && [ -n "$EXPECT" ] || { echo "shrink-check: --cmd and --expect-regex required" >&2; exit 2; }

OUT=$(mktemp)
trap 'rm -f "$OUT"' EXIT

T0=$(date +%s%3N 2>/dev/null || printf '%s000' "$(date +%s)")
if timeout 10 sh -c "$CMD" >"$OUT" 2>&1; then
    RC=0
else
    RC=$?
fi
T1=$(date +%s%3N 2>/dev/null || printf '%s000' "$(date +%s)")
WALL=$((T1 - T0))

if [ "$RC" -eq 0 ]; then
    echo "FAIL: repro exited 0 (did not reproduce failure)" >&2
    exit 1
fi
if ! grep -Eq "$EXPECT" "$OUT"; then
    echo "FAIL: repro exited $RC but did not match error class ($EXPECT):" >&2
    tail -n 10 "$OUT" >&2
    exit 1
fi
if [ "$WALL" -gt "$MAX_MS" ]; then
    echo "FAIL: repro took ${WALL}ms > ${MAX_MS}ms — shrink smaller!" >&2
    exit 1
fi

echo "SHRINK-CHECK: PASS (rc=$RC, wall=${WALL}ms <= ${MAX_MS}ms, error class matched)"
exit 0
