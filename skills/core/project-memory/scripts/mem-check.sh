#!/bin/sh
# mem-check.sh — Validate a project memory file: grammar, section typing, evidence pointers, budget (POSIX sh)
# Usage: mem-check.sh [--repo <dir>] [--file <memory.md>]
set -eu

usage() {
    cat <<'EOF'
Usage: mem-check.sh [--repo <dir>] [--file <memory.md>]

Checks <repo>/<meta>/memory/MEMORY.md (meta = $AI_META_DIR, default ".ai", else "vic"):
  - the four sections exist, in order: ## Constraints, ## Active, ## Lessons, ## Archive
  - every entry is one line:
      - [YYYY-MM-DD] [P|status|actor|#tag...] **headline** ∵ cause ∴ action src: ptr[, ptr]
  - section typing: Constraints = P0|active|User
                    Active      = P1 or P2|active
                    Lessons     = P1|lesson
                    Archive     = P2|archived-ref, src = an existing <meta>/memory/archive/*.md
  - every src pointer resolves: path, path:N, path:N-M (repo-relative, N-M inside the file),
    or the opaque forms trace:<session>:N-M, rev:<id>, https://...
  - no duplicate entry; size <= $MEM_MAX_LINES lines (120) and $MEM_MAX_BYTES bytes (12000)
Exit 0 on PASS, 1 on FAIL.
EOF
}

REPO="."
FILE=""
while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --repo) REPO="$2"; shift 2 ;;
        --file) FILE="$2"; shift 2 ;;
        *) echo "mem-check: unknown arg: $1" >&2; exit 2 ;;
    esac
done

META="${AI_META_DIR:-.ai}"
[ -d "$REPO/$META" ] || { [ -d "$REPO/vic" ] && META="vic"; }
[ -n "$FILE" ] || FILE="$REPO/$META/memory/MEMORY.md"
MAX_LINES="${MEM_MAX_LINES:-120}"
MAX_BYTES="${MEM_MAX_BYTES:-12000}"

if [ ! -s "$FILE" ]; then
    printf 'FAIL: missing or empty memory file: %s\n' "$FILE" >&2
    exit 1
fi

FAILS=0
fail() { printf 'FAIL: %s\n' "$1" >&2; FAILS=$((FAILS + 1)); }

LINES=$(wc -l < "$FILE" | tr -d ' ')
BYTES=$(wc -c < "$FILE" | tr -d ' ')
[ "$LINES" -le "$MAX_LINES" ] || fail "over budget: $LINES lines > $MAX_LINES (consolidate)"
[ "$BYTES" -le "$MAX_BYTES" ] || fail "over budget: $BYTES bytes > $MAX_BYTES (consolidate)"

# Grammar + section typing. Prints one "PTR<TAB>line<TAB>pointer" row per src pointer to check below.
ROWS=$(awk -v meta="$META" '
    function bad(msg) { printf "ERR\t%d\t%s\n", NR, msg }
    /^## / { s = substr($0, 4); want = order[s]
             if (want == "") { bad("unknown section: " s); next }
             if (want != seen + 1) bad("section out of order: " s)
             seen = want; sec = s; next }
    BEGIN { order["Constraints"] = 1; order["Active"] = 2; order["Lessons"] = 3; order["Archive"] = 4 }
    /^- / {
        if (sec == "") { bad("entry before any section"); next }
        if (dup[$0]++) bad("duplicate entry")
        if ($0 !~ /^- \[[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]\] \[P[012]\|(active|lesson|archived-ref)\|(User|Agent|Joint)\|(#[a-z0-9][a-z0-9-]*)+\] \*\*[^*]+\*\* ∵ .+ ∴ .+ src: [^ ].*$/) {
            bad("entry grammar: - [YYYY-MM-DD] [P|status|actor|#tags] **headline** ∵ cause ∴ action src: ptr"); next }
        split($0, f, "] \\["); split(f[2], t, "|")
        p = substr(t[1], 1); st = t[2]; ac = t[3]
        if (sec == "Constraints" && !(p == "P0" && st == "active" && ac == "User")) bad("Constraints entries must be P0|active|User")
        if (sec == "Active" && !((p == "P1" || p == "P2") && st == "active")) bad("Active entries must be P1 or P2 with status active")
        if (sec == "Lessons" && !(p == "P1" && st == "lesson")) bad("Lessons entries must be P1|lesson")
        if (sec == "Archive" && !(p == "P2" && st == "archived-ref")) bad("Archive entries must be P2|archived-ref")
        src = $0; sub(/.* src: /, "", src)
        n = split(src, ptr, /, */)
        for (i = 1; i <= n; i++) {
            if (sec == "Archive" && ptr[i] !~ "^" meta "/memory/archive/[^/]+\\.md$") bad("archive src must be " meta "/memory/archive/<name>.md")
            printf "PTR\t%d\t%s\n", NR, ptr[i]
        }
        next }
    /^[[:space:]]*$/ || /^# / || /^<!--.*-->$/ { next }
    { bad("stray line (entries start with \"- \", sections with \"## \")") }
    END { if (seen != 4) printf "ERR\t0\tmissing sections: need ## Constraints, ## Active, ## Lessons, ## Archive\n" }
' "$FILE")

TAB=$(printf '\t')
OLDIFS=$IFS
IFS='
'
for row in $ROWS; do
    IFS=$TAB read -r kind ln val <<EOF
$row
EOF
    IFS='
'
    case "$kind" in
        ERR) fail "line $ln: $val" ;;
        PTR)
            case "$val" in
                trace:*:[0-9]*-[0-9]*|rev:?*|https://?*) ;;
                trace:*|rev:*) fail "line $ln: malformed pointer: $val" ;;
                *)
                    path=${val%%:*}
                    range=""
                    [ "$path" = "$val" ] || range=${val#*:}
                    if [ ! -f "$REPO/$path" ]; then
                        fail "line $ln: pointer to missing file: $val"
                    elif [ -n "$range" ]; then
                        lo=${range%-*}
                        hi=${range#*-}
                        n=$(wc -l < "$REPO/$path" | tr -d ' ')
                        case "$lo$hi" in
                            *[!0-9]*|'') fail "line $ln: malformed line range: $val" ;;
                            *) if [ "$lo" -lt 1 ] || [ "$hi" -lt "$lo" ] || [ "$hi" -gt "$n" ]; then
                                   fail "line $ln: range outside file ($n lines): $val"
                               fi ;;
                        esac
                    fi
                    ;;
            esac
            ;;
    esac
done
IFS=$OLDIFS

if [ "$FAILS" -gt 0 ]; then
    printf 'MEM-CHECK: FAIL (%d error(s)) %s\n' "$FAILS" "$FILE" >&2
    exit 1
fi
printf 'MEM-CHECK: PASS %s (%s lines, %s bytes)\n' "$FILE" "$LINES" "$BYTES"
