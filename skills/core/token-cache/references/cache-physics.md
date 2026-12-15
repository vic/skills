# Prompt/KV-Cache Physics, Research Basis & Templates

## 1. Empirical & Published Research Foundations

### A. View-Oriented Conversation Compiler (`arXiv:2603.29678v3`, Zhang & Agrawala, Stanford 2026)
- **Core insight:** Raw agent JSONL transcripts grow past 10,000 lines, dominated by tool output and harness markup, while decisions sit in sparse assistant/user/tool-call nodes.
- **4-stage compiler pipeline:** `lex` (drop zero-content telemetry, ANSI, base64, `<system-reminder>`) -> `parse` (typed IR: `user`, `assistant`, `thinking`, `tool_call`, `tool_result`, `compaction`) -> `assign monotonic line numbers ONCE` -> `lower to 3 views`:
  - `V_full`: lossless canonical coordinate system (`sed -n 'S,Ep' full.txt`). Because transcripts are append-only, earlier coordinates stay stable as the session grows.
  - `V_ui`: turn structure + assistant text + 1-line tool summaries with `(full:S-E)` pointers.
  - `V_adapt(ρ)`: relevance-filtered projection keeping semantic role tags (`[tool_call]` = intention vs `[tool_result]` = observation) + `(full:S-E)` pointers.
- **Measured AppWorld gains (Claude Code 2.1.81, 168 normal + 416 challenge tasks):**
  - Opus+Opus: reflector cost **22.1M -> 7.6M tokens** (**124K -> 43K/analysis**, **-65%**), pass rate **+1.1 to +1.6 pts**, optimal memory **12.0 KB**.
  - Sonnet+Sonnet: **20.5M -> 8.8M** (**115K -> 49K/analysis**, **-57%**), pass rate **+2.4 to +3.3 pts**, memory **23.4 KB -> 15.5 KB**.
  - Haiku+Sonnet: **23.3M -> 12.6M** (**131K -> 71K/analysis**, **-46%**), pass rate **+1.2 to +4.2 pts**.

### B. Observation Masking & Context Rot
- **Observation Masking (`arXiv:2508.21433`, Lindenbauer et al. 2025):** Replacing older bulky tool outputs with compact placeholders/pointers matches LLM summarization quality at **~50% lower token cost** and zero extra LLM latency.
- **Context Length Alone Hurts (`arXiv:2510.05381`, Du et al. 2025; Chroma Context Rot, Hong et al. 2025):** Performance drops **13.9% to 85%** purely from longer input length even when retrieval is perfect. Short, clean fresh contexts beat bloated inherited contexts on both cost and accuracy.
- **Trajectory Redundancy (Xiao et al. 2025):** 40%–60% of tokens in coding-agent traces are redundant tool outputs and repeated file reads.

### C. Empirical Antigravity (`CHECKPOINT` & `/btw`) Mechanics (`NSPbuilder/AGYmem` + Live Transcript Probes)
- `transcript_full.jsonl` is strictly append-only; `PLANNER_RESPONSE` records expose exact `input_tokens`, `cache_read_tokens`, `output_tokens`.
- Compaction appends a distinct `type == "CHECKPOINT"` line without truncating earlier lines.
- **Timing quirk on `/compact <prompt>`:** `PreInvocation(0)` fires *before* `CHECKPOINT` is appended; any system injection at that step gets compacted away. Run `/compact` alone first, then send the next prompt.
- **Why `/btw` cannot share the parent's KV prefix:** The forked branch receives its own unique `Conversation ID`, `Artifact Directory Path`, and `<side_question>` block inside the system prompt (before turn 0), causing `cache_read_tokens: 0` on turn 1 and forcing a full cold prefill of the inherited parent history.

### D. Provider KV-Cache Mechanics (Claude vs Gemini)
- **Anthropic Claude:** Explicit/automatic `cache_control` breakpoints; 5-minute default TTL (refreshed free on hit) or optional 1-hour TTL; cache write carries a **1.25x–2x** premium while cache read is **~0.1x** (break-even at 2–3 hits). Parallel same-model workers with byte-identical system prompt + tool definitions + `PREFIX.md` **can** hit the same cached prefix!
- **Google Gemini:** Implicit/automatic Radix-tree prefix caching (~5–10m idle eviction window; discounted cache reads) plus explicit Context Caching API for very large static corpora. Requires exact token-0 prefix match; sitting idle past the implicit TTL evicts the prefix and causes a full cold re-prefill.
- **Cross-Provider (Gemini <-> Claude):** Hardware KV states never cross providers. Cross-provider savings come from **eliminating redundant reads**: compile once to `<meta>/cache/PREFIX.md` (`<= 12 KB`) + `<meta>/cache/CAPSULE-<id>.md` (`<= 4 KB`), so both Gemini and Claude ingest compact, verified coordinates instead of raw files or raw logs.

---

## 2. Fresh-Agent Spawn Recipes (Zero Inherited Bloat)

### Antigravity: Fresh Independent Peer Conversation (Zero Parent History)
Use `ConversationService/CreateConversation` so the new agent starts with an empty transcript (no `/btw` inheritance) and returns a `conversationId` you can message directly:

```sh
curl -sS -X POST \
  "http://$ANTIGRAVITY_LS_ADDRESS/product.v1.ConversationService/CreateConversation" \
  -H "Content-Type: application/json" \
  -H "Connect-Protocol-Version: 1" \
  -H "x-antigravity-csrf-token: $ANTIGRAVITY_CSRF_TOKEN" \
  -d '{
    "projectId": "'"$ANTIGRAVITY_PROJECT_ID"'",
    "title": "Worker: <slice>",
    "model": "flash",
    "prompt": [{"text": "Read ONLY <meta>/cache/PREFIX.md and <meta>/cache/handoff-<slug>/CAPSULE.md. Do not scan the repo. Task: <exact 5-line spec>."}]
  }'
```

### Claude Code: Shared-Prefix Parallel Workers
1. Keep the agent prompt file, enabled tool list, and `<meta>/cache/PREFIX.md` **byte-identical** across all parallel workers in the wave.
2. Put `<meta>/cache/PREFIX.md` verbatim as the first block, and place per-worker slice + `<meta>/cache/CAPSULE-<slug>.md` strictly **after** it at the tail.
3. Dispatch all sibling workers in one burst so they land within the same 5-minute warm window.

### Cross-Model Relay (Gemini <-> Claude)
1. Sender runs `scripts/cache-capsule.sh --transcript <own.jsonl> --out-dir <meta>/cache/handoff-<slug> --query "<topic>"`.
2. Receiver (other provider, fresh session) reads ONLY:
   - `<meta>/cache/PREFIX.md` (wave-frozen invariants, `<= 12 KB`)
   - `<meta>/cache/handoff-<slug>/CAPSULE.md` (compiled trajectory + pointers, `<= 4 KB`)
3. Receiver dereferences verbatim lines via `sed -n 'S,Ep' <meta>/cache/handoff-<slug>/full.txt` or `sed -n 'S,Ep' <repo-file>` ONLY for the exact blocks it edits or verifies.

---

## 3. Templates

### Wave-Frozen Prefix (`<meta>/cache/PREFIX.md`, `<= 12 KB`)
```markdown
# Project Prefix Pack (Wave-Frozen Static Context)
<!-- STATIC ONLY: No timestamps, no commit hashes, no session IDs, no active task status. -->

## Invariants & Hard Laws
- [P0] <Non-negotiable invariant> ∵ <reason> ∴ <enforcement>

## Architecture & Module Map
- `<path/dir>`: <1-line responsibility + public boundary>

## Canonical Signatures & Contracts
- `<file:L1-L20>`: `<exact signature or wire protocol>`

## Canonical Commands & Verification Oracles
- Build: `<cmd>`
- Test / Negative Control: `<cmd>`
```

### Compiled Handoff Capsule (`CAPSULE.md`, `<= 4 KB`)
Produced automatically by `scripts/cache-capsule.sh`:
```markdown
# Handoff Capsule
- Source: `<format>` (`full.txt` = N lines; dereference any pointer with `sed -n 'S,Ep' full.txt`)
- Telemetry: turns=T chr=XX.X% cold_spikes=C

## Goals
- (full:S-E) <user goal>

## Latest Assistant Conclusions
- (full:S-E) <distilled outcome / decision>

## Touched & Read Files (Zero Re-Read Index)
- `<path>` (reads=R edits=E; last full:S-E)

## Adaptive Matches (`<query>`)
- [role] (full:S-E) <matched line>
```
