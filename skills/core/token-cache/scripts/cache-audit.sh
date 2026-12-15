#!/bin/sh
# cache-audit.sh — Prompt/KV-cache telemetry auditor for Antigravity & Claude Code JSONL transcripts (POSIX sh + jq)
# Usage: cache-audit.sh [--spike-min <tokens>] [--ttl-secs <secs>] <transcript.jsonl>
set -eu

usage() {
    cat <<'EOF'
Usage: cache-audit.sh [--spike-min <tokens>] [--ttl-secs <secs>] <transcript.jsonl>

Audits a Claude Code (~/.claude/projects/*/*.jsonl) or Antigravity
(<artifacts>/.system_generated/logs/transcript*.jsonl) transcript and prints:
  - Total input, cache_read, cache_create, output tokens and Cache Hit Rate (CHR %)
  - Cold-miss spikes (turns where cache_read == 0 and input >= --spike-min, default 20000),
    classified as: cold-start | idle-ttl-eviction (gap >= --ttl-secs, default 300s) |
    prefix-bust-or-compaction (gap < --ttl-secs)
  - Tool-output bloat ratio (tool result chars vs assistant text chars)
  - Repeated file reads (same file path read >= 2 times)

Exit 0 on success, 2 on bad args/missing file. Needs jq.
EOF
}

die() { printf 'cache-audit: %s\n' "$1" >&2; exit 2; }

SPIKE_MIN=20000
TTL_SECS=300
FILE=""

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --spike-min) [ $# -ge 2 ] || die "--spike-min needs a number"; SPIKE_MIN="$2"; shift 2 ;;
        --ttl-secs) [ $# -ge 2 ] || die "--ttl-secs needs a number"; TTL_SECS="$2"; shift 2 ;;
        -*) die "unknown option: $1" ;;
        *) [ -z "$FILE" ] || die "unexpected extra arg: $1"; FILE="$1"; shift ;;
    esac
done

[ -n "$FILE" ] || { usage >&2; exit 2; }
[ -f "$FILE" ] || die "transcript not found: $FILE"
command -v jq >/dev/null 2>&1 || die "jq not found"

jq -rn --argjson spike_min "$SPIKE_MIN" --argjson ttl_secs "$TTL_SECS" --slurpfile recs "$FILE" '
  def parse_ts:
    if . == null or . == "" then null
    else
      (tostring | sub("\\.[0-9]+Z$"; "Z") | sub("\\+[0-9][0-9]:[0-9][0-9]$"; "Z") | sub("-[0-9][0-9]:[0-9][0-9]$"; "Z"))
      | try fromdateiso8601 catch null
    end;

  def is_agy:
    ($recs | any(type == "object" and has("step_index")));

  def is_claude:
    ($recs | any(type == "object" and has("message") and (.type == "assistant" or .type == "user")));

  def norm_turns:
    if is_agy then
      [ $recs[] | select(type == "object" and .type == "PLANNER_RESPONSE") | {
          id: (.step_index // 0),
          ts: ((.created_at // "") | parse_ts),
          model: (.model // "unknown"),
          inp: ((.input_tokens // 0) | tonumber),
          cread: ((.cache_read_tokens // 0) | tonumber),
          ccreate: ((.cache_creation_tokens // 0) | tonumber),
          out: ((.output_tokens // 0) | tonumber)
        } ]
    elif is_claude then
      [ $recs | to_entries[] | select(.value | type == "object" and .type == "assistant" and (.message.usage != null)) | {
          id: (.key + 1),
          ts: ((.value.timestamp // "") | parse_ts),
          model: (.value.message.model // "unknown"),
          inp: ((.value.message.usage.input_tokens // 0) | tonumber),
          cread: ((.value.message.usage.cache_read_input_tokens // 0) | tonumber),
          ccreate: ((.value.message.usage.cache_creation_input_tokens // 0) | tonumber),
          out: ((.value.message.usage.output_tokens // 0) | tonumber)
        } ]
    else [] end;

  def checkpoints:
    if is_agy then
      [ $recs[] | select(type == "object" and .type == "CHECKPOINT") | (.step_index // 0) ]
    elif is_claude then
      [ $recs | to_entries[] | select(.value | type == "object" and .isCompactSummary == true) | (.key + 1) ]
    else [] end;

  def read_paths:
    if is_agy then
      [ $recs[] | select(type == "object" and .type == "PLANNER_RESPONSE")
        | (.tool_calls // [])[]
        | select((.name // "") | test("^(read_file|view_file|Read)$"))
        | (.args.Path // .args.path // .args.AbsolutePath // .args.file_path // empty)
        | tostring ]
    elif is_claude then
      [ $recs[] | select(type == "object" and .type == "assistant" and (.message.content | type == "array"))
        | .message.content[]
        | select(.type == "tool_use" and ((.name // "") | test("^(Read|read_file)$")))
        | (.input.file_path // .input.path // .input.Path // empty)
        | tostring ]
    else [] end;

  def bloat_stats:
    if is_agy then
      {
        asst: ([ $recs[] | select(type == "object" and .type == "PLANNER_RESPONSE") | ((.content // "") | tostring | length) ] | add // 0),
        tool: ([ $recs[] | select(type == "object" and .type == "GENERIC") | ((.content // "") | tostring | length) ] | add // 0)
      }
    elif is_claude then
      {
        asst: ([ $recs[] | select(type == "object" and .type == "assistant" and (.message.content | type == "array"))
                 | .message.content[] | select(.type == "text") | ((.text // "") | tostring | length) ] | add // 0),
        tool: ([ $recs[] | select(type == "object" and .type == "user" and (.message.content | type == "array"))
                 | .message.content[] | select(.type == "tool_result")
                 | ((.content // "") | if type == "string" then length else (tojson | length) end) ] | add // 0)
      }
    else { asst: 0, tool: 0 } end;

  (if is_agy then "antigravity" elif is_claude then "claude-code" else "unknown" end) as $fmt
  | norm_turns as $turns
  | checkpoints as $ckpts
  | ($turns | map(.inp) | add // 0) as $tot_in
  | ($turns | map(.cread) | add // 0) as $tot_cr
  | ($turns | map(.ccreate) | add // 0) as $tot_cc
  | ($turns | map(.out) | add // 0) as $tot_out
  | ($tot_in + $tot_cr + $tot_cc) as $denom
  | (if $denom > 0 then (($tot_cr * 1000 / $denom) | round / 10) else 0 end) as $chr
  | (reduce range(0; $turns | length) as $i (
      { spikes: [], prev_ts: null, prev_id: 0 };
      ($turns[$i]) as $t
      | .prev_id as $pid
      | (if ($t.ts != null and .prev_ts != null) then ($t.ts - .prev_ts) else null end) as $gap
      | (if ($t.cread == 0 and $t.inp >= $spike_min) then
          (if $i == 0 then "cold-start"
           elif ($ckpts | any(. > $pid and . < $t.id)) then "post-compaction"
           elif ($gap != null and $gap >= $ttl_secs) then "idle-ttl-eviction"
           else "prefix-bust-or-compaction" end) as $cause
          | .spikes += [{ id: $t.id, inp: $t.inp, gap: $gap, cause: $cause }]
         else . end)
      | .prev_ts = ($t.ts // .prev_ts)
      | .prev_id = $t.id
    ) | .spikes) as $spikes
  | (bloat_stats) as $bloat
  | (if $bloat.asst > 0 then (($bloat.tool * 10 / $bloat.asst) | round / 10) else 0 end) as $ratio
  | (read_paths | group_by(.) | map({ path: .[0], count: length }) | map(select(.count >= 2)) | sort_by(-.count) | .[0:10]) as $dups
  | "=== CACHE AUDIT (\($fmt)) ===",
    "turns=\($turns | length) checkpoints=\($ckpts | length) models=\([$turns[].model] | unique | join(","))",
    "tokens: input=\($tot_in) cache_read=\($tot_cr) cache_create=\($tot_cc) output=\($tot_out)",
    "CHR=\($chr)% (target >= 85.0%) cold_spikes=\($spikes | length)",
    "bloat: tool_chars=\($bloat.tool) assistant_chars=\($bloat.asst) tool_to_asst_ratio=\($ratio)x",
    "--- COLD-MISS SPIKES (cache_read==0 & input>=\($spike_min)) ---",
    (if ($spikes | length) == 0 then "  (none)"
     else $spikes[] | "  step=\(.id) input=\(.inp) gap_s=\(.gap // "n/a") cause=\(.cause)" end),
    "--- REPEATED FILE READS (count>=2) ---",
    (if ($dups | length) == 0 then "  (none)"
     else $dups[] | "  reads=\(.count) path=\(.path)" end)
'
