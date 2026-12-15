#!/bin/sh
# selftest.sh — Armed PASS + FAIL (negative-control) self-test suite for token-cache scripts (POSIX sh)
set -eu

DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

FAILS=0
ok()   { printf 'PASS: %s\n' "$1"; }
fail() { printf 'FAIL: %s\n' "$1" >&2; FAILS=$((FAILS + 1)); }

# 1. Synthetic Antigravity transcript with idle-TTL spike, repeated file read, and checkpoint
AGY_LOG="$TMP/agy.jsonl"
cat <<'EOF' > "$AGY_LOG"
{"step_index":0,"type":"USER_INPUT","created_at":"2026-06-01T10:00:00Z","content":"<USER_REQUEST>\nRefactor parser bounds check\n</USER_REQUEST>"}
{"step_index":1,"type":"PLANNER_RESPONSE","created_at":"2026-06-01T10:00:01Z","model":"gemini-pro","input_tokens":25000,"cache_read_tokens":0,"output_tokens":300,"content":"Reading parser module.","tool_calls":[{"name":"read_file","args":{"Path":"src/parser.rs"}}]}
{"step_index":2,"type":"GENERIC","created_at":"2026-06-01T10:00:02Z","content":"fn parse() { /* 500 lines */ }"}
{"step_index":3,"type":"PLANNER_RESPONSE","created_at":"2026-06-01T10:00:10Z","model":"gemini-pro","input_tokens":1500,"cache_read_tokens":25000,"output_tokens":400,"content":"Checking parser again.","tool_calls":[{"name":"read_file","args":{"Path":"src/parser.rs"}}]}
{"step_index":4,"type":"PLANNER_RESPONSE","created_at":"2026-06-01T10:12:00Z","model":"gemini-pro","input_tokens":30000,"cache_read_tokens":0,"output_tokens":500,"content":"Fixed bounds check in src/parser.rs with zero-copy slice."}
{"step_index":5,"type":"CHECKPOINT","created_at":"2026-06-01T10:12:10Z","input_tokens":1000,"cache_read_tokens":30000,"output_tokens":500,"content":"Compacted summary."}
{"step_index":6,"type":"PLANNER_RESPONSE","created_at":"2026-06-01T10:12:15Z","model":"gemini-pro","input_tokens":22000,"cache_read_tokens":0,"output_tokens":200,"content":"Resumed cleanly after checkpoint."}
EOF

OUT_AGY=$("$DIR/cache-audit.sh" "$AGY_LOG")
printf '%s\n' "$OUT_AGY" | grep -q 'CACHE AUDIT (antigravity)' || fail "agy audit format"
printf '%s\n' "$OUT_AGY" | grep -q 'step=1 .*cause=cold-start' || fail "agy cold-start spike missing"
printf '%s\n' "$OUT_AGY" | grep -q 'step=4 .*cause=idle-ttl-eviction' || fail "agy idle-ttl-eviction missing"
printf '%s\n' "$OUT_AGY" | grep -q 'step=6 .*cause=post-compaction' || fail "agy post-compaction spike missing"
printf '%s\n' "$OUT_AGY" | grep -q 'reads=2 path=src/parser.rs' || fail "agy repeated file read missing"
ok "cache-audit.sh (Antigravity: cold-start, idle-ttl-eviction, post-compaction, repeated read)"

# 2. Synthetic Claude Code transcript with high CHR + tool_use/tool_result
CC_LOG="$TMP/claude.jsonl"
cat <<'EOF' > "$CC_LOG"
{"type":"user","timestamp":"2026-06-01T11:00:00Z","message":{"role":"user","content":"Add negative test for cache eviction"}}
{"type":"assistant","timestamp":"2026-06-01T11:00:05Z","message":{"model":"claude-sonnet-4-6","usage":{"input_tokens":100,"cache_creation_input_tokens":18000,"cache_read_input_tokens":0,"output_tokens":200},"content":[{"type":"text","text":"Inspecting cache.go."},{"type":"tool_use","id":"tu_1","name":"Read","input":{"file_path":"pkg/cache.go"}}]}}
{"type":"user","timestamp":"2026-06-01T11:00:06Z","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"tu_1","content":"package cache\nfunc Evict() {}\n"}]}}
{"type":"assistant","timestamp":"2026-06-01T11:00:15Z","message":{"model":"claude-sonnet-4-6","usage":{"input_tokens":50,"cache_creation_input_tokens":500,"cache_read_input_tokens":18000,"output_tokens":150},"content":[{"type":"text","text":"Added negative test in pkg/cache_test.go; all tests pass."}]}}
EOF

OUT_CC=$("$DIR/cache-audit.sh" "$CC_LOG")
printf '%s\n' "$OUT_CC" | grep -q 'CACHE AUDIT (claude-code)' || fail "claude audit format"
printf '%s\n' "$OUT_CC" | grep -q 'cache_read=18000' || fail "claude cache_read missing"
ok "cache-audit.sh (Claude Code: CHR + cache_read/cache_create)"

# 3. cache-capsule.sh on BOTH formats + pointer round-trip verification + budget cap
CAP_AGY="$TMP/cap-agy"
"$DIR/cache-capsule.sh" --transcript "$AGY_LOG" --out-dir "$CAP_AGY" --query "bounds check" --max-bytes 2048 >/dev/null
[ -s "$CAP_AGY/full.txt" ] && [ -s "$CAP_AGY/ui.txt" ] && [ -s "$CAP_AGY/CAPSULE.md" ] || fail "agy capsule missing outputs"
CAP_SZ=$(wc -c < "$CAP_AGY/CAPSULE.md" | tr -d ' ')
[ "$CAP_SZ" -le 2048 ] || fail "agy capsule exceeded max-bytes ($CAP_SZ > 2048)"
grep -q 'bounds check' "$CAP_AGY/CAPSULE.md" || fail "agy adaptive match missing"
# Verify first (full:S-E) pointer actually resolves inside full.txt
PTR=$(grep -oE 'full:[0-9]+-[0-9]+' "$CAP_AGY/CAPSULE.md" | head -n 1 | sed 's/full://')
[ -n "$PTR" ] || fail "agy capsule missing full:S-E pointer"
S=$(printf '%s' "$PTR" | cut -d- -f1)
E=$(printf '%s' "$PTR" | cut -d- -f2)
DEREF=$(sed -n "${S},${E}p" "$CAP_AGY/full.txt")
printf '%s\n' "$DEREF" | grep -q '^@@ ' || fail "agy pointer $PTR did not resolve to block header"
ok "cache-capsule.sh (Antigravity: shared coordinates, adaptive view, budget <= 2048B)"

CAP_CC="$TMP/cap-cc"
"$DIR/cache-capsule.sh" --transcript "$CC_LOG" --out-dir "$CAP_CC" --query "Evict" >/dev/null
grep -q 'pkg/cache.go' "$CAP_CC/CAPSULE.md" || fail "claude file index missing"
grep -q '\[tool_result\]' "$CAP_CC/CAPSULE.md" || fail "claude adaptive role tag missing"
ok "cache-capsule.sh (Claude Code: file index + role-tagged adaptive view)"

# 4. prefix-freeze.sh PASS + negative controls (volatile timestamp, UUID, mid-wave mutation, over-budget)
PROJ="$TMP/proj"
mkdir -p "$PROJ/.ai"
"$DIR/prefix-freeze.sh" init --repo "$PROJ" >/dev/null
"$DIR/prefix-freeze.sh" seal --repo "$PROJ" >/dev/null
"$DIR/prefix-freeze.sh" verify --repo "$PROJ" >/dev/null
ok "prefix-freeze.sh (init + seal + verify PASS)"

# Negative control A: mid-wave drift MUST fail verify
printf '\n- accidental mid-wave edit\n' >> "$PROJ/.ai/cache/PREFIX.md"
if "$DIR/prefix-freeze.sh" verify --repo "$PROJ" >/dev/null 2>&1; then
    fail "negative control FAILED: mid-wave edit was not caught by verify"
else
    ok "prefix-freeze.sh NEG-A (mid-wave drift rejected)"
fi

# Negative control B: ISO timestamp in static prefix MUST fail seal
printf '\n- Updated 2026-06-01T12:00:00Z\n' >> "$PROJ/.ai/cache/PREFIX.md"
if "$DIR/prefix-freeze.sh" seal --repo "$PROJ" >/dev/null 2>&1; then
    fail "negative control FAILED: ISO timestamp was accepted into static prefix"
else
    ok "prefix-freeze.sh NEG-B (volatile ISO timestamp rejected)"
fi

# Negative control C: UUID in static prefix MUST fail seal
cat <<'EOF' > "$PROJ/.ai/cache/PREFIX.md"
# Static Prefix
- session 12345678-1234-1234-1234-123456789abc
EOF
if "$DIR/prefix-freeze.sh" seal --repo "$PROJ" >/dev/null 2>&1; then
    fail "negative control FAILED: UUID was accepted into static prefix"
else
    ok "prefix-freeze.sh NEG-C (volatile UUID rejected)"
fi

# Negative control D: over-budget prefix MUST fail seal
"$DIR/prefix-freeze.sh" init --repo "$PROJ" >/dev/null
if "$DIR/prefix-freeze.sh" seal --repo "$PROJ" --max-bytes 10 >/dev/null 2>&1; then
    fail "negative control FAILED: over-budget prefix accepted"
else
    ok "prefix-freeze.sh NEG-D (over-budget prefix rejected)"
fi

if [ "$FAILS" -gt 0 ]; then
    printf 'SELFTEST: FAIL (%d error(s))\n' "$FAILS" >&2
    exit 1
fi
printf 'SELFTEST: PASS (all positive + 4 negative controls verified)\n'
exit 0
