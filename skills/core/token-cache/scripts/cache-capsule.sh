#!/bin/sh
# cache-capsule.sh — VCC-style shared-coordinate trace compiler & bounded handoff capsule builder (POSIX sh + jq + awk)
# Compiles a Claude Code or Antigravity JSONL transcript into:
#   <out-dir>/full.txt     — lossless canonical coordinate system (sed -n 'S,Ep' full.txt)
#   <out-dir>/ui.txt       — compact user/assistant trajectory + 1-line tool summaries with (full:S-E) pointers
#   <out-dir>/CAPSULE.md   — bounded (<= --max-bytes, default 4000) cross-agent/cross-model handoff capsule
# Usage: cache-capsule.sh --transcript <file.jsonl> --out-dir <dir> [--query <regex>] [--max-bytes <N>]
set -eu

usage() {
    cat <<'EOF'
Usage: cache-capsule.sh --transcript <file.jsonl> --out-dir <dir> [--query <regex>] [--max-bytes <N>]

Compiles a Claude Code (~/.claude/projects/*/*.jsonl) or Antigravity
(<artifacts>/.system_generated/logs/transcript*.jsonl) transcript into three shared-coordinate artifacts:
  <out-dir>/full.txt    Canonical lossless transcript; every pointer (full:S-E) resolves with sed -n 'S,Ep' full.txt
  <out-dir>/ui.txt      Trajectory overview (turns + 1-line tool summaries with pointers; tool bodies & thinking elided)
  <out-dir>/CAPSULE.md  Bounded handoff pack (<= --max-bytes, default 4000 B) for fresh Gemini or Claude agents:
                        user goals, latest assistant conclusions, touched/read file index, and optional --query matches.

Exit 0 on success, 2 on bad args/missing files. Needs jq and awk.
EOF
}

die() { printf 'cache-capsule: %s\n' "$1" >&2; exit 2; }

TRANSCRIPT=""
OUT_DIR=""
QUERY=""
MAX_BYTES=4000

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --transcript) [ $# -ge 2 ] || die "--transcript needs a file"; TRANSCRIPT="$2"; shift 2 ;;
        --out-dir) [ $# -ge 2 ] || die "--out-dir needs a dir"; OUT_DIR="$2"; shift 2 ;;
        --query) [ $# -ge 2 ] || die "--query needs a regex"; QUERY="$2"; shift 2 ;;
        --max-bytes) [ $# -ge 2 ] || die "--max-bytes needs a number"; MAX_BYTES="$2"; shift 2 ;;
        *) die "unknown arg: $1" ;;
    esac
done

[ -n "$TRANSCRIPT" ] && [ -n "$OUT_DIR" ] || { usage >&2; exit 2; }
[ -f "$TRANSCRIPT" ] || die "transcript not found: $TRANSCRIPT"
command -v jq >/dev/null 2>&1 || die "jq not found"

mkdir -p "$OUT_DIR"
FULL="$OUT_DIR/full.txt"
UI="$OUT_DIR/ui.txt"
CAPSULE="$OUT_DIR/CAPSULE.md"

# 1. Lex + parse + emit canonical full.txt (VCC Stage 1-3: shared line-number coordinate system).
#    Every content line is prefixed with two spaces so headers (`@@ <role> ...`) are unambiguous.
jq -rs '
  def clean:
    gsub("<system-reminder>[\\s\\S]*?</system-reminder>"; "")
    | gsub("<ADDITIONAL_METADATA>[\\s\\S]*?</ADDITIONAL_METADATA>"; "")
    | gsub("<USER_SETTINGS_CHANGE>[\\s\\S]*?</USER_SETTINGS_CHANGE>"; "")
    | gsub("\u001b\\[[0-9;?]*[A-Za-z]"; "")
    | gsub("\r"; "");

  def body_text:
    if type == "string" then .
    elif type == "array" then
      map(if .type == "text" then (.text // "")
          elif .type == "image" then "[image]"
          else tojson end) | join("\n")
    else tojson end;

  def fmt_args:
    if type == "object" then
      [to_entries[] | "\(.key): " + (if (.value | type) == "string" then
        (if (.value | test("\n")) then "|\n" + (.value | split("\n") | map("  " + .) | join("\n")) else .value end)
      else (.value | tojson) end)] | join("\n")
    else tojson end;

  (any(type == "object" and has("step_index"))) as $is_agy
  | (if $is_agy then
      [ .[] | select(type == "object")
        | if .type == "USER_INPUT" then
            { role: "user", meta: "step=\(.step_index // 0)", text: ((.content // "") | gsub("</?USER_REQUEST>"; "") | clean) }
          elif .type == "CHECKPOINT" then
            { role: "compaction", meta: "step=\(.step_index // 0)", text: ((.content // "") | clean) }
          elif .type == "PLANNER_RESPONSE" then
            (.step_index // 0) as $s
            | (if ((.thinking // "") | length) > 0 then { role: "thinking", meta: "step=\($s)", text: (.thinking | clean) } else empty end),
              (if ((.content // "") | length) > 0 then { role: "assistant", meta: "step=\($s)", text: (.content | clean) } else empty end),
              ((.tool_calls // []) | to_entries[] | {
                role: "tool_call",
                meta: "\(.value.name // "tool") id=s\($s).\(.key)",
                text: ((.value.args // {}) | fmt_args | clean)
              })
          elif .type == "GENERIC" then
            { role: "tool_result", meta: "step=\(.step_index // 0)", text: ((.content // "") | clean) }
          else empty end ]
    else
      (reduce .[] as $r ({};
        if ($r | type == "object" and .type == "assistant" and (.message.content | type == "array")) then
          reduce ($r.message.content[] | select(.type == "tool_use")) as $tu (.; .[$tu.id // ""] = ($tu.name // "tool"))
        else . end)) as $tmap
      | [ to_entries[] | select(.value | type == "object" and (.type == "user" or .type == "assistant") and (.isMeta != true))
        | (.key + 1) as $idx | .value
        | if .isCompactSummary == true then
            { role: "compaction", meta: "rec=\($idx)", text: ((.message.content // "") | body_text | clean) }
          else
            .type as $who
            | ((.message.content // "") | if type == "string" then [{ type: "text", text: . }] elif type == "array" then . else [{ type: "text", text: tojson }] end)[]
            | if .type == "text" then { role: $who, meta: "rec=\($idx)", text: ((.text // "") | clean) }
              elif .type == "thinking" then { role: "thinking", meta: "rec=\($idx)", text: ((.thinking // "") | clean) }
              elif .type == "tool_use" then { role: "tool_call", meta: "\(.name // "tool") id=\(.id // $idx)", text: ((.input // {}) | fmt_args | clean) }
              elif .type == "tool_result" then { role: "tool_result", meta: "\($tmap[.tool_use_id // ""] // "tool") id=\(.tool_use_id // $idx)", text: ((.content // "") | body_text | clean) }
              else empty end
          end ]
    end)
  | .[]
  | select((.text | gsub("[ \t\n]+"; "")) != "")
  | "@@ \(.role) \(.meta)\n" + (.text | split("\n") | map("  " + .) | join("\n")) + "\n"
' "$TRANSCRIPT" > "$FULL"

FULL_LINES=$(wc -l < "$FULL" | tr -d ' ')
FULL_BYTES=$(wc -c < "$FULL" | tr -d ' ')

# 2. Lower full.txt -> ui.txt preserving exact (full:S-E) coordinates (VCC Stage 4: V_ui).
awk '
  function flush_block(    preview) {
    if (role == "") return
    if (role == "user" || role == "assistant" || role == "compaction") {
      printf "%s (full:%d-%d)\n", hdr, bstart, bend
      for (i = 1; i <= nlines; i++) print blines[i]
    } else if (role == "tool_call") {
      preview = first_arg
      if (length(preview) > 100) preview = substr(preview, 1, 97) "..."
      printf "* %s %s (full:%d-%d)\n", hdr_meta, preview, bstart, bend
    }
    role = ""; nlines = 0; first_arg = ""
  }
  /^@@ / {
    flush_block()
    bstart = NR; bend = NR
    hdr = $0
    role = $2
    hdr_meta = substr($0, 4 + length(role) + 1)
    next
  }
  {
    if (role != "") {
      bend = NR
      if (role == "tool_call" && first_arg == "") {
        s = $0; sub(/^  /, "", s)
        if (s != "") first_arg = s
      } else if (role == "user" || role == "assistant" || role == "compaction") {
        nlines++
        blines[nlines] = $0
      }
    }
  }
  END { flush_block() }
' "$FULL" > "$UI"

# 3. Extract structured sections for bounded CAPSULE.md (<= MAX_BYTES).
GOALS=$(awk '
  function emit_goal() {
    if (role == "user" && txt != "") {
      gsub(/[ \t]+/, " ", txt)
      sub(/^ /, "", txt); sub(/ $/, "", txt)
      if (length(txt) > 180) txt = substr(txt, 1, 177) "..."
      printf "- (full:%d-%d) %s\n", bstart, bend, txt
    }
    role = ""; txt = ""
  }
  /^@@ / { emit_goal(); bstart = NR; bend = NR; role = $2; next }
  {
    if (role == "user") {
      bend = NR
      s = $0; sub(/^  /, "", s)
      if (s != "" && length(txt) < 200) txt = (txt == "" ? s : txt " " s)
    }
  }
  END { emit_goal() }
' "$FULL" | tail -n 8)

CONCLUSIONS=$(awk '
  function emit_asst() {
    if (role == "assistant" && txt != "") {
      gsub(/[ \t]+/, " ", txt)
      sub(/^ /, "", txt); sub(/ $/, "", txt)
      if (length(txt) > 220) txt = substr(txt, 1, 217) "..."
      printf "- (full:%d-%d) %s\n", bstart, bend, txt
    }
    role = ""; txt = ""
  }
  /^@@ / { emit_asst(); bstart = NR; bend = NR; role = $2; next }
  {
    if (role == "assistant") {
      bend = NR
      s = $0; sub(/^  /, "", s)
      if (s != "" && length(txt) < 260) txt = (txt == "" ? s : txt " " s)
    }
  }
  END { emit_asst() }
' "$FULL" | tail -n 6)

FILES_IDX=$(awk '
  function rec_file() {
    if (role == "tool_call" && fpath != "") {
      if (tool ~ /^(read_file|view_file|Read)$/) reads[fpath]++
      else if (tool ~ /^(edit_file|write_file|Edit|Write|MultiEdit)$/) edits[fpath]++
      else other[fpath]++
      last_ptr[fpath] = bstart "-" bend
      if (!(fpath in seen)) { order[++n] = fpath; seen[fpath] = 1 }
    }
    role = ""; tool = ""; fpath = ""
  }
  /^@@ / { rec_file(); bstart = NR; bend = NR; role = $2; tool = $3; next }
  {
    if (role == "tool_call") {
      bend = NR
      if (fpath == "" && $0 ~ /^  (Path|AbsolutePath|file_path|path|TargetFile): /) {
        p = $0; sub(/^  [^:]+: /, "", p)
        if (p != "" && p != "|") fpath = p
      }
    }
  }
  END {
    rec_file()
    limit = n > 12 ? 12 : n
    for (i = n - limit + 1; i <= n; i++) {
      if (i < 1) continue
      f = order[i]
      printf "- `%s` (reads=%d edits=%d; last full:%s)\n", f, reads[f]+0, edits[f]+0, last_ptr[f]
    }
  }
' "$FULL")

ADAPT=""
if [ -n "$QUERY" ]; then
    ADAPT=$(awk -v q="$QUERY" '
      function flush_m() {
        if (matched != "") {
          if (length(matched) > 160) matched = substr(matched, 1, 157) "..."
          printf "- [%s] (full:%d-%d) %s\n", role, bstart, bend, matched
        }
        matched = ""
      }
      /^@@ / { flush_m(); bstart = NR; bend = NR; role = $2; next }
      {
        bend = NR
        if (matched == "" && $0 ~ q) {
          s = $0; sub(/^  /, "", s); gsub(/[ \t]+/, " ", s)
          matched = s
        }
      }
      END { flush_m() }
    ' "$FULL" | tail -n 10)
fi

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
AUDIT_SUMMARY=""
if [ -x "$SCRIPT_DIR/cache-audit.sh" ]; then
    AUDIT_SUMMARY=$("$SCRIPT_DIR/cache-audit.sh" "$TRANSCRIPT" | grep -E '^(turns=|CHR=)' | tr '\n' ' ' | sed 's/ $//')
fi

# Assemble CAPSULE.md cleanly inside MAX_BYTES (truncate body safely if over cap, keeping footer intact)
TMP_CAP="$OUT_DIR/.capsule.tmp"
{
    printf '# Handoff Capsule (Compiled Trace View)\n'
    printf -- '- Coordinates: `full.txt` (%s lines, %s B) · `ui.txt` · Dereference any pointer with `sed -n '\''S,Ep'\'' %s`\n' "$FULL_LINES" "$FULL_BYTES" "$FULL"
    [ -n "$AUDIT_SUMMARY" ] && printf -- '- Telemetry: %s\n' "$AUDIT_SUMMARY"
    printf '\n## User Goals\n'
    if [ -n "$GOALS" ]; then printf '%s\n' "$GOALS"; else printf -- '- (none)\n'; fi
    printf '\n## Latest Assistant Conclusions\n'
    if [ -n "$CONCLUSIONS" ]; then printf '%s\n' "$CONCLUSIONS"; else printf -- '- (none)\n'; fi
    printf '\n## Touched & Read Files (Zero Re-Read Index)\n'
    if [ -n "$FILES_IDX" ]; then printf '%s\n' "$FILES_IDX"; else printf -- '- (none)\n'; fi
    if [ -n "$QUERY" ]; then
        printf '\n## Adaptive View Matches (`%s`)\n' "$QUERY"
        if [ -n "$ADAPT" ]; then printf '%s\n' "$ADAPT"; else printf -- '- (no matches)\n'; fi
    fi
} > "$TMP_CAP"

CAP_BYTES=$(wc -c < "$TMP_CAP" | tr -d ' ')
if [ "$CAP_BYTES" -gt "$MAX_BYTES" ]; then
    KEEP=$((MAX_BYTES - 96))
    [ "$KEEP" -gt 200 ] || KEEP=200
    head -c "$KEEP" "$TMP_CAP" > "$CAPSULE"
    printf '\n\n[truncated to %s B budget; inspect ui.txt or sed -n S,Ep full.txt]\n' "$MAX_BYTES" >> "$CAPSULE"
else
    mv "$TMP_CAP" "$CAPSULE"
fi
rm -f "$TMP_CAP"

FINAL_CAP_BYTES=$(wc -c < "$CAPSULE" | tr -d ' ')
UI_BYTES=$(wc -c < "$UI" | tr -d ' ')
SRC_BYTES=$(wc -c < "$TRANSCRIPT" | tr -d ' ')
printf 'CACHE-CAPSULE: PASS src=%sB full=%sB(%sL) ui=%sB capsule=%sB(<=%sB) out=%s\n' \
    "$SRC_BYTES" "$FULL_BYTES" "$FULL_LINES" "$UI_BYTES" "$FINAL_CAP_BYTES" "$MAX_BYTES" "$CAPSULE"
