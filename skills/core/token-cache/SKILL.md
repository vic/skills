---
name: token-cache
description: Maximal prompt/KV-cache engineering and cross-model (Gemini + Claude) token conservation on a single project — wave-frozen PREFIX.md, fresh-context agent spawning (no forked /btw bloat), VCC-style compiled pointer-indexed transcript capsules (zero whole-file re-reads), idle-TTL & solo-/compact defenses, asymmetric model tiering, and live JSONL cache-hit telemetry. Use when orchestrating multi-agent teams, handing off context to a fresh agent (same or different model), diagnosing high token burn or cache misses, or setting up a long-horizon project session.
---

# TOKEN-CACHE ENGINEERING LAW (global, Gemini + Claude)

**North Star KPI:** **Cache Hit Rate (`CHR`) = `cache_read / (input + cache_read + cache_create)` >= 85%** on every multi-turn session, while keeping fresh-agent handoff payloads **<= 4 KB** with **zero whole-file re-reads**.

Every token you avoid sending—or hit from a warm KV prefix at 0.03x–0.10x cost—saves both budget and reasoning quality (context length alone degrades reasoning by 13.9%–85% even under perfect retrieval).

**Assets in this skill:**
- `references/cache-physics.md` — research basis (VCC `arXiv:2603.29678v3`, observation masking `arXiv:2508.21433`, context rot `arXiv:2510.05381`, empirical Antigravity `CHECKPOINT` mechanics, Gemini vs Claude KV-cache rules) + copy-ready templates and spawn snippets.
- `scripts/cache-audit.sh` — audits any Claude Code (`*.jsonl`) or Antigravity (`transcript*.jsonl`) log: exact `CHR %`, classified cold-miss spikes (`cold-start` | `idle-ttl-eviction` | `prefix-bust-or-compaction`), tool-output bloat, and repeated file reads.
- `scripts/cache-capsule.sh` — compiles a Claude Code or Antigravity JSONL transcript into VCC shared-coordinate `full.txt` + `ui.txt` + a bounded (`<= 4 KB`) pointer-indexed handoff capsule (`(full:S-E)` pointers resolvable via `sed -n 'S,Ep' full.txt`).
- `scripts/prefix-freeze.sh` — initializes, seals (SHA-256 lock + volatile-token ban + `<= 12 KB` budget), and verifies `<proj>/<meta>/cache/PREFIX.md` so no mid-wave edit silently busts the prefix cache.
- `scripts/selftest.sh` — armed PASS + FAIL negative-control suite verifying all scripts.

---

## 1. Two-Layer Architecture: Intra-Provider KV Sharing + Cross-Provider Semantic Cache

**Physical truth:** KV tensors **cannot** cross provider boundaries (Gemini TPUs and Anthropic GPUs have distinct tokenizers, weights, and cache clusters). Claiming a shared hardware KV cache between Gemini and Claude is false.

Instead, maximize savings across a heterogeneous Gemini + Claude team with **two orthogonal layers**:

| Layer | Scope | Mechanism | Savings |
|---|---|---|---|
| **Layer A — Shared Byte-Exact Prefix** | Within Gemini OR within Claude | Identical system prompt + identical tool schema + wave-frozen `PREFIX.md` at token 0; all volatile state strictly at tail | **85–95% KV cache hit rate** (0.1x read cost; parallel same-model Claude workers hit the **same** prefix cache) |
| **Layer B — Pointer-Indexed Disk Cache** | Across **Gemini <-> Claude** AND across fresh restarts | Wave-frozen `<meta>/cache/PREFIX.md` (`<= 12 KB`) + compiled `<meta>/cache/CAPSULE-<id>.md` (`<= 4 KB`) with `(full:S-E)` and `path:S-E` coordinates | **50–85% fewer input tokens** on every cross-model handoff; fresh agent never re-reads whole files or raw transcripts |

---

## 2. Three-Strata Temperature Layout (Token-0 Immutability Law)

Prefix caches hash sequentially from **token 0**. **One differing byte early in the prompt invalidates 100% of downstream KV cache** (turning a 1.25x–2x cache write into pure waste). Separate every prompt into three strict strata:

1. **Tier 0 — Frozen Wave Prefix (`<meta>/cache/PREFIX.md`, `<= 12 KB`, SHA-256 sealed):**
   - Stable project invariants, module map, key type signatures, non-negotiable rules, and canonical tool/command idioms.
   - **FORBIDDEN inside Tier 0:** timestamps, dates, session/conversation IDs, UUIDs, git/jj commit hashes, live task counts, "currently working on", or ephemeral logs.
   - **Rule:** Seal once at wave start (`scripts/prefix-freeze.sh seal --repo .`). **NEVER edit mid-wave.** Verify before dispatching parallel workers (`scripts/prefix-freeze.sh verify --repo .`).
2. **Tier 1 — Compiled Handoff Capsule (`<meta>/cache/CAPSULE-<id>.md`, `<= 4 KB`):**
   - Generated deterministically from a parent transcript (`scripts/cache-capsule.sh`) before spawning a fresh agent (whether Gemini or Claude).
   - Contains: distilled goals, settled decisions (`headline ∵ cause ∴ action`), touched file + line-range index, role-tagged `[tool_call]`/`[tool_result]`/`[assistant]` matches, and exact `(full:S-E)` pointers into `full.txt`.
   - The fresh agent reads **ONLY `PREFIX.md` + `CAPSULE-<id>.md`** and dereferences `sed -n 'S,Ep' full.txt` or exact `path:S-E` ranges for the small slice it actually edits.
3. **Tier 2 — Strictly Tail-Only Volatile State:**
   - Current timestamp, revision hash, live `HANDOFF.md`, command output, and current user turn go **strictly at the end** of the final user message.
   - Keep context **append-only**: never rewrite or reorder earlier turns, tool lists, or MCP server definitions mid-session.

---

## 3. Fresh-Context Spawning Law (Never Use `/btw` Forks for Workers)

Forking a fat parent conversation (`/btw` or `fork:`) destroys token economics for three reasons:
1. The branch embeds its own unique conversation ID, artifact path, and branch directive inside the system prompt -> **token-0 mismatch -> 0% cache hit on turn 1** (cold prefill of the entire inherited 200k–400k parent history).
2. Each forked branch diverges immediately and pays its own idle-TTL re-prefill tax whenever it waits.
3. Inherited stale tool outputs induce context rot (lower reasoning quality at higher cost).

**Mandatory spawn policy:**
- **Antigravity (fresh, zero inherited parent context):**
  - Delegated task inside a turn: `invoke_subagent` (fresh context by default).
  - Independent peer agent addressable by conversation ID (`send_message`): call `ConversationService/CreateConversation` (see `references/cache-physics.md`), omit parent history, and pass ONLY `PREFIX.md` + `CAPSULE-<id>.md` + the bounded task spec.
  - Multi-agent board: `/swarm` workers **without** `fork:`.
- **Claude Code (shared-prefix parallel workers):**
  - Spawn fresh workers via `Agent` / peer runner using **byte-identical agent definition + identical tool list + identical wave-frozen `PREFIX.md`** so sibling workers on the same model reuse the warm Anthropic prefix cache instead of cold-writing N separate prefixes.
- **Keep `/btw` strictly for** quick 1-turn read-only side questions when the parent is still small (`< 50k` tokens).

---

## 4. Beating the Idle-TTL Cliff & Compaction Timing Law

Prompt caches expire after a short idle window (**5m default** on Claude unless 1h TTL is enabled; **~5–10m implicit** on Gemini). Sitting idle while waiting on builds or subagents triggers a **full cold re-prefill** on the very next wake-up turn.

1. **Keep waiting coordinators small (`<= 60k` tokens):** A cold miss on a 35k coordinator costs **8–10x less** than a cold miss on a 300k coordinator. Compact *before* launching long asynchronous waits—never after waking up to a 300k cold miss.
2. **Solo `/compact` first (Antigravity empirical rule):** In Antigravity, `/compact <prompt>` runs `PreInvocation(0)` *before* the `CHECKPOINT` record is written, so anything injected in that turn gets compacted away. Run `/compact` **by itself**, then send the next prompt cleanly in the fresh epoch.
3. **Burst-batch turns inside the warm TTL window:** Batch independent read/grep/audit tool calls into parallel turns and batch sibling worker dispatches together instead of dribbling one tool call every 4–6 minutes.
4. **Observation masking over LLM summarization:** Any command output or log `> 60` lines goes to a scratch file; keep only a 1-line receipt + `(path:S-E)` pointer in conversation context. Never burn an LLM call to summarize tool output that a deterministic script can mask.

---

## 5. Asymmetric Model Tiering & Zero-LLM Front-End

Cache writes cost `1.25x–2x` on Claude and cold fills cost `1x` everywhere. **Never cold-fill a frontier model (`opus` / `xhigh`) to do mechanical work:**

| Work Class | Executor | What Enters Frontier Context |
|---|---|---|
| Transcript auditing, trace views, capsule building, prefix checks | Zero-LLM POSIX scripts (`scripts/*.sh`) | `<= 2 KB` receipt or `<= 4 KB` capsule |
| Symbol lookup, callers/callees, file discovery | AST index (`codegraph`) / targeted `rg` | Exact `path:S-E` signature only |
| Bulk test triage, log scanning, mechanical edits | Fast/low tier (`flash_lite` / `flash` / `haiku`) | Pass/fail table + exact failing lines |
| Architecture, proofs, rulings, final diff review | Frontier (`opus` / `xhigh`) | Frozen `PREFIX.md` + `CAPSULE` + minimal diff |

---

## 6. Operational Workflow (Every Project Session)

1. **Wave start (once):**
   ```sh
   scripts/prefix-freeze.sh init --repo .
   # Populate <meta>/cache/PREFIX.md with stable architecture/rules (<= 12 KB, zero timestamps/IDs)
   scripts/prefix-freeze.sh seal --repo .
   ```
2. **Before handing off to a fresh Gemini or Claude agent:**
   ```sh
   scripts/prefix-freeze.sh verify --repo .
   scripts/cache-capsule.sh \
     --transcript <parent-transcript.jsonl> \
     --out-dir <meta>/cache/handoff-<slug> \
     --query "<optional-regex-for-adaptive-view>"
   # Give the fresh agent ONLY: <meta>/cache/PREFIX.md + <meta>/cache/handoff-<slug>/CAPSULE.md + task delta
   ```
3. **After every wave (or whenever token burn spikes):**
   ```sh
   scripts/cache-audit.sh <transcript.jsonl>
   ```
   - `CHR < 80%` -> inspect `COLD-MISS SPIKES`:
     - `idle-ttl-eviction` -> compact coordinator earlier (`<= 60k`) or burst-batch turns.
     - `prefix-bust-or-compaction` -> audit what mutated early in the prompt (`PREFIX.md`, tool list, dynamic headers) and move it to Tier 2 tail.
   - `REPEATED FILE READS` -> promote the repeated interface/contract summary into Tier 0 `PREFIX.md` at the next wave boundary.
4. **Verify skill tooling:** `scripts/selftest.sh` must exit `0` (`SELFTEST: PASS`).

---

## Anti-Patterns (Hard Bans)

| Anti-Pattern | Failure Mode | Required Fix |
|---|---|---|
| Spawning parallel workers with `/btw` or `fork:` | Unique system-prompt ID busts prefix -> 0% hit + N× cold prefill | Spawn fresh empty-context agent + pass `PREFIX.md` + `CAPSULE.md` |
| Pasting raw JSONL or whole source files into briefs | 50–70% redundant tool noise + context rot | Compile with `cache-capsule.sh` and pass `(full:S-E)` / `path:S-E` pointers |
| Putting timestamps, revs, or task IDs in system prompt / `PREFIX.md` | Token-0 hash breaks every turn -> 0% CHR | Seal static `PREFIX.md` via `prefix-freeze.sh`; put volatile data in final turn |
| Editing `PREFIX.md` or swapping MCP tools mid-wave | Invalidates warm KV cache across every active agent | Freeze `PREFIX.md` and tool set per wave |
| Letting a 300k coordinator idle 10m waiting on workers | Idle TTL eviction -> 300k cold re-prefill on wake-up | Keep coordinators `<= 60k`; compact *before* waiting |
| Running `/compact <next task>` in one shot on Antigravity | `PreInvocation` fires pre-checkpoint; injected context is lost | Run `/compact` solo first, then send the next prompt |
