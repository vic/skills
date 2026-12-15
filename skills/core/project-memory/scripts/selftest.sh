#!/bin/sh
# selftest.sh — Armed PASS + FAIL smoke tests for every project-memory script (POSIX sh)
# Usage: selftest.sh
set -eu

case "${1:-}" in
    -h|--help) echo "Usage: selftest.sh   (runs every check on temp fixtures; exit 0 = all pass)"; exit 0 ;;
esac

HERE=$(cd "$(dirname "$0")" && pwd)
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
OK=0
BAD=0
expect() { # expect pass|fail <name> <cmd...>
    want=$1; name=$2; shift 2
    if "$@" >/dev/null 2>&1; then got=pass; else got=fail; fi
    if [ "$got" = "$want" ]; then OK=$((OK + 1)); else BAD=$((BAD + 1)); printf 'SELFTEST MISS: %s (want %s, got %s)\n' "$name" "$want" "$got" >&2; fi
}

# --- fixture repo with a valid memory file ---------------------------------------------
R="$W/repo"
mkdir -p "$R/vic/memory/archive" "$R/src"
seq 1 30 > "$R/src/a.txt"
M="$R/vic/memory/MEMORY.md"
P0='- [2026-01-02] [P0|active|User|#vcs] **Use jj for VCS writes** ∵ owner rule ∴ never git commit src: src/a.txt:3'
P1='- [2026-01-02] [P1|active|Agent|#build#critical] **Cap every eval** ∵ runaway eval froze host ∴ wrap in timeout src: src/a.txt:10-12, rev:abc'
P2='- [2026-01-02] [P2|active|Joint|#ui] **Short replies** ∵ owner reads tails ∴ keep replies short src: trace:s1:5-9'
good() {
    printf '%s\n' '# MEMORY' '' '## Constraints' "$P0" '' '## Active' "$P1" "$P2" '' '## Lessons' '' '## Archive'
}
good > "$M"
check() { "$HERE/mem-check.sh" --repo "$R" --file "$1"; }

expect pass "mem-check valid file" check "$M"
mut() { good | sed "$1" > "$W/m.md"; }
mut 's/P0|active|User/P0|active|Agent/'; expect fail "P0 from Agent (self-promotion)" check "$W/m.md"
mut 's/ src: src\/a.txt:3$//';          expect fail "entry without src" check "$W/m.md"
mut 's/src\/a.txt:10-12/src\/a.txt:10-99/'; expect fail "range past end of file" check "$W/m.md"
mut 's/src\/a.txt:3/src\/gone.txt:3/';   expect fail "pointer to missing file" check "$W/m.md"
mut 's/^## Lessons$/## Notes/';          expect fail "unknown section" check "$W/m.md"
mut "s/^## Active\$/## Active\n$(printf '%s' "$P0" | sed 's/[&/\]/\\&/g')/"; expect fail "P0 in Active section" check "$W/m.md"
mut 's/ ∵ owner rule//';                 expect fail "entry without cause" check "$W/m.md"
mut 's/^## Archive$/## Archive\nfree text line/'; expect fail "stray line" check "$W/m.md"
{ good; printf '%s\n' "$P2"; } > "$W/m.md"; expect fail "duplicate entry" check "$W/m.md"
expect fail "over line budget" env MEM_MAX_LINES=5 "$HERE/mem-check.sh" --repo "$R" --file "$M"

# --- consolidation critic -----------------------------------------------------------------
cp "$M" "$W/before.md"
A="$R/vic/memory/archive/2026-01-build.md"
L='- [2026-01-03] [P1|lesson|Agent|#build] **Bound every long command** ∵ seen twice ∴ always timeout src: src/a.txt:10-12'
PTR='- [2026-01-03] [P2|archived-ref|Joint|#archive] **Build notes (Jan)** ∵ phase closed ∴ read archive src: vic/memory/archive/2026-01-build.md'
printf '%s\n' '# Archive 2026-01' "$P1" > "$A"
printf '%s\n' '# MEMORY' '' '## Constraints' "$P0" '' '## Active' '' '## Lessons' "$L" '' '## Archive' "$PTR" > "$W/after.md"
cc() { "$HERE/mem-consolidate-check.sh" --repo "$R" "$W/before.md" "$1"; }
expect pass "consolidation: archive P1, prune P2, distill lesson" cc "$W/after.md"
sed '/P0|active/d' "$W/after.md" > "$W/x.md";                 expect fail "C1 P0 dropped" cc "$W/x.md"
sed 's/Use jj for VCS writes/Use jj/' "$W/after.md" > "$W/x.md"; expect fail "C1 P0 reworded" cc "$W/x.md"
: > "$A"; printf '# Archive 2026-01\n' > "$A"
expect fail "C4 P1 dropped without archive copy" cc "$W/after.md"
printf '%s\n' '# Archive 2026-01' "$P1" > "$A"
sed 's/src\/a.txt:10-12$/src\/a.txt:20/' "$W/after.md" > "$W/x.md"; expect fail "C3 lesson cites new evidence" cc "$W/x.md"
sed "s/^## Active\$/## Active\n- [2026-01-03] [P1|active|Agent|#x] **Invented** ∵ none ∴ none src: src\/a.txt:1/" "$W/after.md" > "$W/x.md"
expect fail "C3 fabricated active entry" cc "$W/x.md"
sed 's/2026-01-build.md$/2026-01-missing.md/' "$W/after.md" > "$W/x.md"; expect fail "C4 archive pointer to missing file" cc "$W/x.md"

# --- trace compiler -----------------------------------------------------------------------
T="$W/t.jsonl"
{
    printf '%s\n' '{"type":"user","message":{"content":"fix the build <system-reminder>noise</system-reminder>"}}'
    printf '%s\n' '{"type":"user","isMeta":true,"message":{"content":"harness text"}}'
    printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"thinking","thinking":"plan"},{"type":"text","text":"Running diff."},{"type":"tool_use","id":"t1","name":"Bash","input":{"command":"git diff","description":"show diff"}}]}}'
    printf '%s\n' '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t1","content":"@@ -1,2 +1,2 @@\n-old\n+new"}]}}'
    printf '%s\n' '{"type":"progress","data":1}'
} > "$T"
"$HERE/trace-view.sh" full "$T" > "$W/full"
"$HERE/trace-view.sh" ui "$W/full" > "$W/ui"
headers() { grep -c '^@@ ' "$1"; }
grammar() { ! grep -qvE '^(@@ |  |$)' "$1"; }
pointers() { # every trailing (full:S-E) of the ui view spans exactly one block of the full view
    N=$(wc -l < "$1")
    sed -n 's/.*(full:\([0-9,-]*\))$/\1/p' "$2" | tr ',' '\n' | awk -F- -v N="$N" '
        NR == FNR { hdr[FNR] = ($0 ~ /^@@ /); next }
        { c++; if (!hdr[$1] || $2 > N || ($2 < N && !hdr[$2 + 1])) bad++ }
        END { exit (c == 0 || bad > 0) }' "$1" -
}
expect pass "full view: 5 blocks (meta, progress, reminder dropped)" test "$(headers "$W/full")" -eq 5
expect pass "full view: diff hunk stays content, not header" grammar "$W/full"
expect pass "ui pointers resolve to block boundaries" pointers "$W/full" "$W/ui"
sed 's/(full:\([0-9]*\)-/(full:\1+1-/; s/(full:5-/(full:6-/' "$W/ui" > "$W/ui.bad"
expect fail "ui pointer off by one is caught" pointers "$W/full" "$W/ui.bad"
expect pass "ui hides tool output" sh -c "! grep -q '+new' '$W/ui'"
expect pass "grep tags role" sh -c "'$HERE/trace-view.sh' grep '^\\+new' '$W/full' | grep -q '\\[tool_result Bash\\]'"
printf '%s\n' '{"type":"USER_INPUT","step_index":0,"content":"<USER_REQUEST>go</USER_REQUEST>"}' \
    '{"type":"PLANNER_RESPONSE","step_index":1,"content":"ok","tool_calls":[{"name":"run_command","args":{"CommandLine":"ls"}}]}' \
    '{"type":"GENERIC","step_index":2,"content":"a.txt"}' \
    '{"type":"CHECKPOINT","step_index":3,"content":"Resuming from a compaction"}' > "$W/agy.jsonl"
"$HERE/trace-view.sh" full "$W/agy.jsonl" > "$W/agyfull"
expect pass "antigravity transcript: 5 blocks incl. compaction" test "$(headers "$W/agyfull")" -eq 5
expect pass "antigravity compaction block" grep -q '^@@ compaction' "$W/agyfull"

# --- injection hook -----------------------------------------------------------------------
mkdir -p "$R/deep/dir" "$W/art/.system_generated/logs"
inj() { printf '%s' "$2" | "$HERE/mem-inject.sh" "$1"; }
expect pass "claude: inject from a subdirectory" sh -c "printf '{\"cwd\":\"$R/deep/dir\"}' | '$HERE/mem-inject.sh' claude | jq -e '.hookSpecificOutput.additionalContext | test(\"Use jj for VCS\")'"
expect pass "claude: silent outside a project" sh -c "test -z \"\$(printf '{\"cwd\":\"$W\"}' | '$HERE/mem-inject.sh' claude)\""
AG="{\"workspacePaths\":[\"$R\"],\"artifactDirectoryPath\":\"$W/art\"}"
printf '%s\n' '{"type":"USER_INPUT","step_index":0,"content":"hi"}' > "$W/art/.system_generated/logs/transcript_full.jsonl"
expect pass "agy-start injects" sh -c "printf '%s' '$AG' | '$HERE/mem-inject.sh' agy-start | jq -e '.injectSteps[0].systemMessage.systemMessage | test(\"Use jj\")'"
expect pass "agy-invoke quiet without compaction" sh -c "test \"\$(printf '%s' '$AG' | '$HERE/mem-inject.sh' agy-invoke)\" = '{}'"
printf '%s\n' '{"type":"CHECKPOINT","step_index":4,"content":"Resuming from a compaction"}' >> "$W/art/.system_generated/logs/transcript_full.jsonl"
expect pass "agy-invoke injects after compaction" sh -c "printf '%s' '$AG' | '$HERE/mem-inject.sh' agy-invoke | jq -e '.injectSteps | length == 1'"
expect pass "agy-invoke injects once per compaction" sh -c "test \"\$(printf '%s' '$AG' | '$HERE/mem-inject.sh' agy-invoke)\" = '{}'"
expect pass "agy subagent gets nothing" sh -c "test \"\$(printf '{\"workspacePaths\":[\"$R\"],\"agentId\":\"x\"}' | '$HERE/mem-inject.sh' agy-start)\" = '{}'"
expect pass "over budget adds notice" sh -c "printf '{\"cwd\":\"$R\"}' | MEM_MAX_LINES=3 '$HERE/mem-inject.sh' claude | grep -q 'over budget'"
expect fail "bad mode refused" "$HERE/mem-inject.sh" nosuch

if [ "$BAD" -gt 0 ]; then
    printf 'SELFTEST: FAIL (%d of %d)\n' "$BAD" "$((OK + BAD))" >&2
    exit 1
fi
printf 'SELFTEST: PASS (%d checks)\n' "$OK"
