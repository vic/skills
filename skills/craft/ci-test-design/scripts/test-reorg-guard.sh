#!/bin/sh
# test-reorg-guard.sh — Zero-drift test reorganization oracle (POSIX sh)
# Usage:
#   test-reorg-guard.sh snapshot --cmd "<cmd listing test names>" --out <before.txt>
#   test-reorg-guard.sh verify   --before <before.txt> --cmd "<cmd listing test names>"
set -eu

if [ $# -lt 1 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
    cat <<'EOF'
Usage:
  test-reorg-guard.sh snapshot --cmd "<list tests cmd>" --out <before.txt>
  test-reorg-guard.sh verify   --before <before.txt> --cmd "<list tests cmd>"

Enforces zero-drift test reorganization:
  - Asserts count > 0 (positive control — blocks silent 0/0 discovery failures)
  - Sorts test names deterministically and compares exact set + SHA-256 before vs after
EOF
    exit 0
fi

SUB="$1"; shift
CMD=""
OUT=""
BEFORE=""

while [ $# -gt 0 ]; do
    case "$1" in
        --cmd) CMD="$2"; shift 2 ;;
        --out) OUT="$2"; shift 2 ;;
        --before) BEFORE="$2"; shift 2 ;;
        *) echo "test-reorg-guard: unknown arg: $1" >&2; exit 2 ;;
    esac
done

[ -n "$CMD" ] || { echo "test-reorg-guard: --cmd required" >&2; exit 2; }

case "$SUB" in
    snapshot)
        [ -n "$OUT" ] || { echo "snapshot requires --out" >&2; exit 2; }
        sh -c "$CMD" | sort > "$OUT"
        CNT=$(wc -l < "$OUT" | tr -d ' ')
        [ "$CNT" -gt 0 ] || { echo "FAIL: 0 tests discovered (unarmed harness!)" >&2; exit 1; }
        SHA=$(sha256sum "$OUT" | awk '{print $1}')
        echo "SNAPSHOT OK: count=$CNT sha256=$SHA file=$OUT"
        ;;
    verify)
        [ -n "$BEFORE" ] && [ -f "$BEFORE" ] || { echo "verify requires existing --before file" >&2; exit 2; }
        AFTER=$(mktemp)
        trap 'rm -f "$AFTER"' EXIT
        sh -c "$CMD" | sort > "$AFTER"
        CNT=$(wc -l < "$AFTER" | tr -d ' ')
        [ "$CNT" -gt 0 ] || { echo "FAIL: 0 tests discovered after reorg" >&2; exit 1; }
        if diff -u "$BEFORE" "$AFTER"; then
            SHA=$(sha256sum "$AFTER" | awk '{print $1}')
            echo "TEST-REORG-GUARD: PASS (0 drift, count=$CNT, sha256=$SHA)"
            exit 0
        else
            echo "TEST-REORG-GUARD: FAIL (test set drifted during reorganization)" >&2
            exit 1
        fi
        ;;
    *) echo "test-reorg-guard: unknown subcommand '$SUB'" >&2; exit 2 ;;
esac
