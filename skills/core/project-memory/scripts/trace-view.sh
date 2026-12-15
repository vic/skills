#!/bin/sh
# trace-view.sh — Compile an agent transcript (JSONL) into views with shared line numbers (POSIX sh + jq + awk)
# Usage: trace-view.sh full <transcript.jsonl>   > full.txt
#        trace-view.sh ui   <full.txt>
#        trace-view.sh grep <regex> <full.txt>
set -eu

usage() {
    cat <<'EOF'
Usage: trace-view.sh full <transcript.jsonl>      write the full view to stdout
       trace-view.sh ui   <full.txt>               overview: turns + one line per tool call
       trace-view.sh grep <regex> <full.txt>       role-tagged matches with block pointers

The full view is the only coordinate system. Each block starts with a header line
`@@ <role> [<tool>] [id=<tool-use-id>]`, role in
user|assistant|thinking|tool_call|tool_result|compaction.
Reads Claude Code transcripts (~/.claude/projects/<key>/<session>.jsonl) and Antigravity
transcripts (<artifacts>/.system_generated/logs/transcript_full.jsonl).
Every content line is indented by two spaces, in the full and the ui view, so no content line
can look like a header or a pointer line. Control characters are removed.
The ui and grep views read the full view file, so every pointer `(full:S-E)` resolves with:
  sed -n 'S,Ep' full.txt
A transcript only grows, so line numbers of earlier blocks stay valid when it is recompiled.

Dropped as noise: non-conversation records, harness-injected (isMeta) turns,
<system-reminder> blocks, ANSI escapes, image bytes (kept as "[image]").
Needs jq.
EOF
}

die() { printf 'trace-view: %s\n' "$1" >&2; exit 2; }

[ $# -ge 1 ] || { usage >&2; exit 2; }
case "$1" in -h|--help) usage; exit 0 ;; esac
command -v jq >/dev/null 2>&1 || die "jq not found"

full() {
    [ -f "$1" ] || die "no transcript: $1"
    jq -rs '
      def clean: gsub("<system-reminder>[\\s\\S]*?</system-reminder>"; "")
                 | gsub("\u001b\\[[0-9;?]*[A-Za-z]"; "");
      def body: if type == "string" then .
                elif type == "array" then
                  map(if .type == "text" then .text elif .type == "image" then "[image]" else tojson end) | join("\n")
                else tojson end;
      def scalar: if type == "string" then
                    (if test("\n") then "|\n" + (split("\n") | map("  " + .) | join("\n")) else . end)
                  else tojson end;
      def args: if type == "object" then [to_entries[] | "\(.key): \(.value | scalar)"] | join("\n")
                else tojson end;
      # Claude Code lexer: records with .message; tool results named through their tool_use id.
      def claude($names):
        select((.type == "user" or .type == "assistant") and (.isMeta != true))
        | if .isCompactSummary == true then {h: "compaction", t: (.message.content | body)}
          else .type as $who
          | .message.content
          | (if type == "string" then [{type: "text", text: .}] else . end)[]
          | if .type == "text" then {h: $who, t: (.text | clean)}
            elif .type == "thinking" then {h: "thinking", t: (.thinking // "")}
            elif .type == "tool_use" then {h: "tool_call \(.name) id=\(.id)", t: (.input | args)}
            elif .type == "tool_result" then
              {h: "tool_result \($names[.tool_use_id] // "?") id=\(.tool_use_id)", t: (.content | body | clean)}
            else empty end
          end;
      # Antigravity lexer: records with .step_index; a planner step carries text, thinking and
      # calls; GENERIC steps carry tool output. Harness SYSTEM_MESSAGE steps are noise.
      def agy:
        if .type == "USER_INPUT" then
          {h: "user", t: (.content // "" | gsub("</?USER_REQUEST>"; "") | clean)}
        elif .type == "PLANNER_RESPONSE" then
          .step_index as $s
          | (if (.thinking // "") != "" then {h: "thinking", t: .thinking} else empty end),
            (if (.content // "") != "" then {h: "assistant", t: (.content | clean)} else empty end),
            ((.tool_calls // []) | to_entries[]
             | {h: "tool_call \(.value.name) id=s\($s).\(.key)", t: (.value.args | args)})
        elif .type == "GENERIC" then {h: "tool_result ?", t: (.content // "" | clean)}
        elif .type == "ERROR_MESSAGE" then {h: "tool_result error", t: (.content // "" | tostring)}
        elif .type == "CHECKPOINT" then {h: "compaction", t: (.content // "")}
        else empty end;
      (map(select(.type == "assistant") | .message.content
           | select(type == "array") | .[] | select(.type == "tool_use") | {(.id): .name}) | add // {}) as $names
      | .[]
      | if has("step_index") then agy else claude($names) end
      | .t |= (tostring | gsub("[\u0000-\u0008\u000b-\u001f\u007f]"; ""))
      | select(.t | test("\\S"))
      | "@@ \(.h)", (.t | sub("\\s+$"; "") | split("\n") | map("  " + .) | join("\n"))
    ' "$1"
}

# Block ranges from the full view: pass 1 records header lines, pass 2 knows each block end.
ui() {
    [ -f "$1" ] || die "no full view: $1"
    awk '
      NR == FNR { if ($0 ~ /^@@ /) { n++; start[n] = FNR; hdr[n] = $0; if (n > 1) stop[n - 1] = FNR - 1 }
                  last = FNR; next }
      FNR == 1  { stop[n] = last; b = 0;
                  for (i = 1; i <= n; i++) if (role(i) == "tool_result") res[id(i)] = start[i] "-" stop[i] }
      /^@@ / { b++; r = $2
                   if (r == "user" || r == "assistant") printf "\n[%s] (full:%d-%d)\n", r, start[b], stop[b]
                   if (r == "compaction") printf "\n[compaction] (full:%d-%d)\n", start[b], stop[b]
                   if (r == "tool_call") { nm = $3; first = 1; callrng = start[b] "-" stop[b]
                                           rr = res[id(b)]; if (rr != "") callrng = callrng "," rr }
                   next }
      r == "user" || r == "assistant" { print; next }
      r == "tool_call" && first { first = 0; s = substr($0, 3); if (length(s) > 100) s = substr(s, 1, 100) "..."
                                  printf "* %s %s (full:%s)\n", nm, s, callrng }
      function role(i) { split(hdr[i], f, " "); return f[2] }
      function id(i,   k, f, m) { m = split(hdr[i], f, " ")
                                  for (k = 1; k <= m; k++) if (f[k] ~ /^id=/) return substr(f[k], 4)
                                  return "" }
    ' "$1" "$1"
}

grepv() {
    [ -f "$2" ] || die "no full view: $2"
    # ENVIRON, not -v: -v would process backslash escapes in the regex.
    TV_RE="$1" awk '
      BEGIN { re = ENVIRON["TV_RE"] }
      NR == FNR { if ($0 ~ /^@@ /) { n++; start[n] = FNR; if (n > 1) stop[n - 1] = FNR - 1 }
                  last = FNR; next }
      FNR == 1  { stop[n] = last; b = 0 }
      /^@@ / { b++; tag = $2; if ($3 != "" && $3 !~ /^id=/) tag = tag " " $3; next }
      substr($0, 3) ~ re { s = substr($0, 3); if (length(s) > 160) s = substr(s, 1, 160) "..."
                  printf "L%d [%s] %s (full:%d-%d)\n", FNR, tag, s, start[b], stop[b] }
    ' "$2" "$2"
}

case "$1" in
    full) [ $# -eq 2 ] || die "full needs <transcript.jsonl>"; full "$2" ;;
    ui)   [ $# -eq 2 ] || die "ui needs <full.txt>"; ui "$2" ;;
    grep) [ $# -eq 3 ] || die "grep needs <regex> <full.txt>"; grepv "$2" "$3" ;;
    *)    usage >&2; exit 2 ;;
esac
