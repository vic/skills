#!/bin/sh
# prefix-freeze.sh — Wave-immutable static Prefix Pack manager (init | seal | verify) (POSIX sh)
# Usage: prefix-freeze.sh <init|seal|verify> [--repo <dir>] [--file <PREFIX.md>] [--max-bytes <N>]
set -eu

usage() {
    cat <<'EOF'
Usage: prefix-freeze.sh <init|seal|verify> [--repo <dir>] [--file <PREFIX.md>] [--max-bytes <N>]

Manages <repo>/<meta>/cache/PREFIX.md (meta = $AI_META_DIR, default ".ai", else "vic"):
  init    Create a clean static-only PREFIX.md scaffold if absent.
  seal    Validate static-only constraints (<= --max-bytes, default 12000; zero volatile
          timestamps, UUIDs, session IDs, or live rev markers) and write PREFIX.sha256.
  verify  Verify PREFIX.md passes static checks AND matches PREFIX.sha256 byte-for-byte
          (prevents accidental mid-wave edits from busting prompt/KV caches).

Exit 0 on PASS, 1 on validation/drift failure, 2 on usage error.
EOF
}

die() { printf 'prefix-freeze: %s\n' "$1" >&2; exit 2; }

[ $# -ge 1 ] || { usage >&2; exit 2; }
CMD="$1"; shift
case "$CMD" in -h|--help) usage; exit 0 ;; esac

REPO="."
FILE=""
MAX_BYTES="${PREFIX_MAX_BYTES:-12000}"

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --repo) [ $# -ge 2 ] || die "--repo needs a dir"; REPO="$2"; shift 2 ;;
        --file) [ $# -ge 2 ] || die "--file needs a path"; FILE="$2"; shift 2 ;;
        --max-bytes) [ $# -ge 2 ] || die "--max-bytes needs a number"; MAX_BYTES="$2"; shift 2 ;;
        *) die "unknown arg: $1" ;;
    esac
done

META="${AI_META_DIR:-.ai}"
[ -d "$REPO/$META" ] || { [ -d "$REPO/vic" ] && META="vic"; }
[ -n "$FILE" ] || FILE="$REPO/$META/cache/PREFIX.md"
LOCK="${FILE%.md}.sha256"

hash_file() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        die "neither sha256sum nor shasum found"
    fi
}

check_static() {
    f="$1"
    [ -s "$f" ] || { printf 'FAIL: missing or empty prefix file: %s\n' "$f" >&2; return 1; }
    bytes=$(wc -c < "$f" | tr -d ' ')
    fails=0
    if [ "$bytes" -gt "$MAX_BYTES" ]; then
        printf 'FAIL: prefix over budget: %s bytes > %s (trim to keep KV prefix compact)\n' "$bytes" "$MAX_BYTES" >&2
        fails=$((fails + 1))
    fi
    # Reject volatile tokens outside HTML comments that bust token-0 prefix stability
    bad=$(awk '
        /^[[:space:]]*<!--.*-->[[:space:]]*$/ { next }
        /[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}/ { printf "line %d: ISO timestamp busts prefix cache: %s\n", NR, $0 }
        /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/ { printf "line %d: UUID/session ID busts prefix cache: %s\n", NR, $0 }
        /^(UPDATED|CURRENT_REV|SESSION_ID|CONVERSATION_ID)[[:space:]]*[:=]/ { printf "line %d: volatile header busts prefix cache: %s\n", NR, $0 }
    ' "$f")
    if [ -n "$bad" ]; then
        printf 'FAIL: volatile content in static prefix %s:\n%s\n' "$f" "$bad" >&2
        fails=$((fails + 1))
    fi
    [ "$fails" -eq 0 ]
}

case "$CMD" in
    init)
        mkdir -p "$(dirname "$FILE")"
        if [ -f "$FILE" ]; then
            printf 'PREFIX-INIT: exists (%s)\n' "$FILE"
            exit 0
        fi
        cat <<'EOF' > "$FILE"
# Project Prefix Pack (Wave-Frozen Static Context)
<!-- STATIC ONLY: No ISO timestamps, no UUIDs/session IDs, no live rev headers. Edit only between waves. -->

## Invariants & Hard Laws
- [P0] Add non-negotiable project invariants here.

## Architecture & Module Map
- `src/`: 1-line module boundary description.

## Canonical Signatures & Contracts
- `path:L1-L20`: exact interface or protocol contract.

## Canonical Commands & Verification Oracles
- Build: `<cmd>`
- Verify: `<cmd>`
EOF
        printf 'PREFIX-INIT: created %s\n' "$FILE"
        ;;
    seal)
        check_static "$FILE" || exit 1
        h=$(hash_file "$FILE")
        printf '%s\n' "$h" > "$LOCK"
        bytes=$(wc -c < "$FILE" | tr -d ' ')
        printf 'PREFIX-SEAL: PASS sha256=%s bytes=%s file=%s\n' "$h" "$bytes" "$FILE"
        ;;
    verify)
        check_static "$FILE" || exit 1
        if [ ! -s "$LOCK" ]; then
            printf 'FAIL: missing wave lock %s (run prefix-freeze.sh seal)\n' "$LOCK" >&2
            exit 1
        fi
        want=$(tr -d ' \t\r\n' < "$LOCK")
        got=$(hash_file "$FILE")
        if [ "$want" != "$got" ]; then
            printf 'FAIL: mid-wave prefix drift in %s (locked=%s current=%s) — re-seal only at wave boundary\n' "$FILE" "$want" "$got" >&2
            exit 1
        fi
        bytes=$(wc -c < "$FILE" | tr -d ' ')
        printf 'PREFIX-VERIFY: PASS sha256=%s bytes=%s\n' "$got" "$bytes"
        ;;
    *)
        die "unknown command: $CMD (expected init | seal | verify)"
        ;;
esac
