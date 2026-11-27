#!/bin/sh
# verify-repo.sh — Master mechanical verifier for the public `skills` flake (POSIX sh)
# Enforces:
#   1. Zero project/personal/local-path leakage (with an armed control!)
#   2. 100% valid YAML frontmatter across skills/*/*/SKILL.md and agents/*/*.md
#   3. 100% POSIX sh syntax clean (`sh -n`) + executable bit on all scripts & hooks & bin
#   4. 100% Yen Nix style compliance under lib/ and modules/ (<=1 let/file, zero with/rec/throw)
set -eu

ROOT="${1:-.}"
FAILS=0
fail() { printf 'FAIL: %s\n' "$1" >&2; FAILS=$((FAILS + 1)); }
pass() { printf 'PASS: %s\n' "$1"; }

# 1. Leak scan across all tracked/publishable files (relative to ROOT so /home/<user> never triggers ./vic/*)
LEAK_RE='(~/hk|/home/vic|/Users/vic|192\.168\.|aegis\.gastown|den-ag-design|den-hoag|vic-headless|vic-ws|stigi|tupu|libtupu|bench-tree|whole\.dl|frodo|vini|sysinit|(^|[^[:alnum:]_])(snx|srs|dnet|sini)([^[:alnum:]_]|$)|ned\.run)'
SCANNED_CNT=$(cd "$ROOT" && find . -type f \
    -not -path './.jj/*' \
    -not -path './.git/*' \
    -not -path './vic/*' \
    -not -path './result*' \
    -not -name 'verify-repo.sh' \
    -not -name 'flake.lock' | wc -l | tr -d ' ')
if [ "$SCANNED_CNT" -lt 1 ]; then
    fail "armed file-scan control FAILED (0 files scanned)"
fi
LEAK_HITS=$(cd "$ROOT" && find . -type f \
    -not -path './.jj/*' \
    -not -path './.git/*' \
    -not -path './vic/*' \
    -not -path './result*' \
    -not -name 'verify-repo.sh' \
    -not -name 'flake.lock' \
    -exec grep -Eni "$LEAK_RE" {} + 2>/dev/null || true)

# Armed control: verify the regex actually matches a known sentinel string
if ! printf '%s\n' '/home/vic/hk/stigi' | grep -Eqi "$LEAK_RE"; then
    fail "armed leak-scan control FAILED (regex did not fire on known bad input)"
fi

if [ -n "$LEAK_HITS" ]; then
    fail "personal/local/project leak(s) detected (scanned $SCANNED_CNT files):"
    printf '%s\n' "$LEAK_HITS" | head -n 40 >&2
else
    pass "zero personal/local/project leaks across $SCANNED_CNT files (armed controls verified)"
fi

# 2. Skill YAML frontmatter check
SKILL_CNT=0
for md in $(find "$ROOT/skills" -mindepth 3 -maxdepth 3 -name 'SKILL.md' 2>/dev/null | sort); do
    SKILL_CNT=$((SKILL_CNT + 1))
    dir_name=$(basename "$(dirname "$md")")
    first=$(head -n 1 "$md")
    if [ "$first" != "---" ] || ! head -n 12 "$md" | grep -Eq "^name:[[:space:]]*${dir_name}[[:space:]]*$" || ! head -n 18 "$md" | grep -q '^description:'; then
        fail "invalid or mismatched frontmatter in $md (expected name: $dir_name)"
    fi
done
if [ "$SKILL_CNT" -gt 0 ]; then
    pass "skill frontmatter valid ($SKILL_CNT skills)"
fi

# 3. Agent YAML frontmatter check
AGENT_CNT=0
for md in $(find "$ROOT/agents" -mindepth 2 -maxdepth 2 -name '*.md' -not -path '*/_contracts/*' 2>/dev/null | sort); do
    AGENT_CNT=$((AGENT_CNT + 1))
    first=$(head -n 1 "$md")
    if [ "$first" != "---" ] || ! head -n 12 "$md" | grep -q '^name:' || ! head -n 12 "$md" | grep -q '^model:' || ! head -n 12 "$md" | grep -q '^effort:'; then
        fail "invalid agent frontmatter in $md (must declare name, model, effort)"
    fi
done
if [ "$AGENT_CNT" -gt 0 ]; then
    pass "agent frontmatter valid ($AGENT_CNT agents)"
fi

# 4. POSIX sh syntax check + executable bit on all scripts, hooks, bin
SH_CNT=0
for s in $(find "$ROOT/skills" "$ROOT/hooks" "$ROOT/bin" "$ROOT/scripts" -type f \( -name '*.sh' -o -path '*/bin/*' \) 2>/dev/null | sort); do
    SH_CNT=$((SH_CNT + 1))
    if [ ! -x "$s" ]; then
        fail "script not executable: $s"
    fi
    if ! sh -n "$s" 2>&1; then
        fail "sh syntax error in $s"
    fi
done
if [ "$SH_CNT" -gt 0 ]; then
    pass "POSIX sh syntax & executable bit valid ($SH_CNT scripts)"
fi

# 5. Yen Nix style check under lib/ and modules/
NIX_CNT=0
for nf in $(find "$ROOT/lib" "$ROOT/modules" -type f -name '*.nix' 2>/dev/null | sort); do
    NIX_CNT=$((NIX_CNT + 1))
    # Count `let` keywords outside comments/strings (line-leading or preceded by whitespace)
    LETS=$(awk '
        /^[[:space:]]*#/ { next }
        {
            s = $0
            sub(/#.*/, "", s)
            gsub(/"([^"\\]|\\.)*"/, "\"\"", s)
            while (match(s, /(^|[^[:alnum:]_-])let([^[:alnum:]_-]|$)/)) {
                c++
                s = substr(s, RSTART + RLENGTH)
            }
        }
        END { print c + 0 }
    ' "$nf")
    if [ "$LETS" -gt 1 ]; then
        fail "Yen style violation in $nf: $LETS 'let' blocks (max 1 at top of file)"
    fi
    if grep -En '(^|[^[:alnum:]_-])(with|rec|throw|abort)([^[:alnum:]_-]|$)' "$nf" | grep -v '^[0-9]*:[[:space:]]*#' >/dev/null 2>&1; then
        # Ignore occurrences inside double-quoted strings
        BAD_NIX=$(awk '
            /^[[:space:]]*#/ { next }
            {
                s = $0
                sub(/#.*/, "", s)
                gsub(/"([^"\\]|\\.)*"/, "\"\"", s)
                if (s ~ /(^|[^[:alnum:]_-])(with|rec|throw|abort)([^[:alnum:]_-]|$)/) {
                    printf "%s:%d: %s\n", FILENAME, NR, $0
                }
            }
        ' "$nf")
        if [ -n "$BAD_NIX" ]; then
            fail "Yen style violation (with/rec/throw/abort) in $nf:"
            printf '%s\n' "$BAD_NIX" >&2
        fi
    fi
done
if [ "$NIX_CNT" -gt 0 ]; then
    pass "Yen Nix style laws valid ($NIX_CNT Nix files)"
fi

if [ "$FAILS" -gt 0 ]; then
    printf 'VERIFY-REPO: FAIL (%d error(s))\n' "$FAILS" >&2
    exit 1
fi
printf 'VERIFY-REPO: PASS (skills=%d agents=%d scripts=%d nix=%d)\n' "$SKILL_CNT" "$AGENT_CNT" "$SH_CNT" "$NIX_CNT"
exit 0
