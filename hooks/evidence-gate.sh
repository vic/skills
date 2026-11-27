#!/bin/sh
# evidence-gate.sh — Experiment-before-implementation PreToolUse gate (POSIX sh, project-agnostic)
# Opt-in per repo via <main>/<AI_META_DIR>/evidence-gate.conf (one guarded glob per line).
# Config env:
#   AI_META_DIR       — project metadata dir (default: ".ai"; falls back to "vic" if .ai absent)
#   AI_STUB_MAX_SEC   — STUB throwaway ablation window in seconds (default: 1800 = 30 min)
#   AI_EVIDENCE_REGEX — optional ERE required for the `evidence:` field on PASS (default: non-empty)
set -eu

IN=$(cat 2>/dev/null || true)
[ -n "$IN" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

TOOL=$(printf '%s' "$IN" | jq -r '.tool_name // ""')
CWD=$(printf '%s' "$IN" | jq -r '.cwd // ""')
META="${AI_META_DIR:-.ai}"
STUB_MAX="${AI_STUB_MAX_SEC:-1800}"
EV_RE="${AI_EVIDENCE_REGEX:-.+}"

deny() { printf 'evidence-gate: %s\n' "$1" >&2; exit 2; }

root_of() {
    d="$1"
    while [ -n "$d" ] && [ "$d" != "/" ]; do
        if [ -d "$d/.jj" ] || [ -d "$d/.git" ] || [ -f "$d/.git" ]; then
            printf '%s\n' "$d"
            return 0
        fi
        d=$(dirname "$d")
    done
    return 1
}

main_of() {
    r="$1"
    if [ -f "$r/.jj/repo" ]; then
        p=$(cat "$r/.jj/repo")
        case "$p" in /*) ;; *) p="$r/.jj/$p" ;; esac
        dirname "$(dirname "$(realpath -m "$p" 2>/dev/null || echo "$p")")"
    else
        printf '%s\n' "$r"
    fi
}

gate_file() {
    f="$1"
    r=$(root_of "$(dirname "$f")" 2>/dev/null || true)
    [ -n "$r" ] || return 0
    m=$(main_of "$r")

    conf="$m/$META/evidence-gate.conf"
    if [ ! -f "$conf" ] && [ "$META" = ".ai" ] && [ -f "$m/vic/evidence-gate.conf" ]; then
        META="vic"
        conf="$m/vic/evidence-gate.conf"
    fi
    [ -f "$conf" ] || return 0

    rel="${f#"$r"/}"
    hit=0
    while IFS= read -r g || [ -n "$g" ]; do
        case "$g" in ""|\#*) continue ;; esac
        # shellcheck disable=SC2254
        case "$rel" in
            $g) hit=1; break ;;
        esac
    done < "$conf"
    [ "$hit" -eq 1 ] || return 0

    if [ "$r" = "$m" ]; then
        t="$m/$META/evidence/default.md"
    else
        t="$m/$META/evidence/$(basename "$r").md"
    fi

    [ -f "$t" ] || deny "no evidence ticket for $rel. Create $t first (measured, locus, baseline, stub, predicted, evidence, verdict: STUB|PASS|FAIL)."

    v=$(sed -n 's/^verdict:[[:space:]]*//p' "$t" | head -n 1)
    case "$v" in
        PASS)
            for k in measured locus baseline stub predicted evidence; do
                grep -Eq "^${k}:[[:space:]]*[^[:space:]]" "$t" || deny "ticket $t says PASS but '$k' is empty"
            done
            ev=$(sed -n 's/^evidence:[[:space:]]*//p' "$t" | head -n 1)
            printf '%s' "$ev" | grep -Eq "$EV_RE" || deny "ticket $t: evidence '$ev' does not match required pattern ($EV_RE)"
            return 0
            ;;
        STUB)
            age=$(( $(date +%s) - $(stat -c %Y "$t") ))
            [ "$age" -le "$STUB_MAX" ] || deny "STUB ablation window expired ($((age / 60))m) for $t: revert stub and set verdict PASS or FAIL"
            return 0
            ;;
        FAIL)
            deny "ticket $t says FAIL: lever is dead, zero production code allowed"
            ;;
        *)
            deny "ticket $t has invalid or missing verdict (STUB | PASS | FAIL)"
            ;;
    esac
}

case "$TOOL" in
    Edit|Write|MultiEdit|NotebookEdit)
        f=$(printf '%s' "$IN" | jq -r '.tool_input.file_path // .tool_input.notebook_path // ""')
        [ -n "$f" ] || exit 0
        case "$f" in /*) ;; *) f="$CWD/$f" ;; esac
        gate_file "$f"
        ;;
    Bash)
        c=$(printf '%s' "$IN" | jq -r '.tool_input.command // ""')
        printf '%s' "$c" | grep -Eq '(^|[^[:alnum:]_])(sed|perl)[[:space:]][^|;&]*(-[a-zA-Z0-9]*i|--in-place)' || exit 0
        for w in $c; do
            w=$(printf '%s' "$w" | tr -d "\"';")
            case "$w" in -*|*/*|*.*)
                case "$w" in -*) continue ;; esac
                case "$w" in
                    /*) [ -e "$w" ] && gate_file "$w" ;;
                    *)  [ -e "$CWD/$w" ] && gate_file "$CWD/$w" ;;
                esac
            ;; esac
        done
        ;;
esac
exit 0
