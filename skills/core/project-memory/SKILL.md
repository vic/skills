---
name: project-memory
description: Project memory law (ALL projects, Claude Code AND Antigravity) — one hot memory file per project at <proj>/<meta>/memory/MEMORY.md (meta = vic/ or .ai/), injected at session start and again after every compaction, one-line causal entries with mandatory evidence pointers, lessons reflected from compiled session traces (overview -> role-tagged search -> verbatim lines), and budget-triggered consolidation with a mechanical critic. Use when a durable preference, constraint, decision or pitfall appears, at task end, after a failure, when the hook says the memory is over budget, and before writing HANDOFF at high context.
---

# PROJECT MEMORY LAW (global)

**Core law:** a rule the agent learned is worth keeping only if the next session sees it, can trust it, and can check it. Memory that is not injected is lost. An entry without evidence is a rumor. A file that only grows stops being read.

**Stack:** `/vic-stack` — mirror new P0 and P1 entries to the shared knowledge store (ledger label `ledger:<proj>/memory/<slug>`). `/handoff` owns session resume (`HANDOFF.md`, `state.md`); this skill owns durable rules. Cross-project facts belong in the shared store, not here.

**Assets in this skill:**
- `references/format.md` — memory file template, entry grammar and examples, hook registration for Claude Code and Antigravity, reflector and consolidator briefs.
- `scripts/mem-check.sh` — grammar, section typing, evidence pointers resolve, no duplicates, budget.
- `scripts/mem-consolidate-check.sh` — critic C1-C5 for a consolidation (before vs after), all mechanical.
- `scripts/trace-view.sh` — compiles a Claude Code or Antigravity transcript into a full view and two projections (`ui`, `grep`) that share its line numbers.
- `scripts/mem-inject.sh` — the hook for both harnesses (`claude`, `agy-start`, `agy-invoke`).
- `scripts/selftest.sh` — armed PASS + FAIL tests for all of the above.

---

## 1. One File, Typed Sections

- **Path:** `<proj>/<meta>/memory/MEMORY.md`, archive in `<proj>/<meta>/memory/archive/<YYYY-MM>-<topic>.md`. `<meta>` = `$AI_META_DIR`, default `.ai`, else `vic`. It is versioned with the rest of `<meta>/`.
- **Sections, in this order, never removed:** `## Constraints` · `## Active` · `## Lessons` · `## Archive`.
- **Entry = exactly one line:**
  `- [YYYY-MM-DD] [P0|active|User|#tag] **headline** ∵ cause ∴ action src: pointer[, pointer]`
- **Section typing** (`mem-check.sh` rejects anything else):

| Section | Allowed | Meaning |
|---|---|---|
| Constraints | `P0` · `active` · `User` | owner preference or hard constraint; never pruned |
| Active | `P1` or `P2` · `active` · any actor | decisions, verified pitfalls, live context |
| Lessons | `P1` · `lesson` · any actor | reusable rule distilled from finished work |
| Archive | `P2` · `archived-ref` · `src:` = an archive file | pointer to archived entries |

- **P0 only from the owner.** An agent never writes P0 on its own authority: it writes P1 and asks. This blocks self-promotion of agent guesses into hard rules.
- **`∵` and `∴` are mandatory.** A fact without its cause cannot be judged later; a fact without its action cannot be applied.
- **`src:` is mandatory and must resolve:** `path`, `path:N`, `path:N-M` (repo-relative, checked against the file), `rev:<commit>`, `trace:<session>:N-M` (lines of the compiled full view, §3), `https://...`.
- **Budget:** `<= 120` lines and `<= 12000` bytes (`MEM_MAX_LINES`, `MEM_MAX_BYTES`). The whole file enters every session, so every byte is paid every time.

## 2. Write Triggers (and what never to write)

Write at the moment of the event, not at session end:
1. The owner states a durable preference, ban, or rule -> P0 (`User`).
2. A design decision is settled -> P1 with the rejected alternative in `∵`.
3. A non-obvious pitfall is verified (it cost real effort to find) -> P1 `#critical` when it caused a failure.
4. A phase ends -> P1 or P2 handoff takeaway (the next steps go to `HANDOFF.md`, not here).
5. Context reaches the `/context` 70% threshold -> write unsaved conclusions BEFORE `HANDOFF.md`.

Never write: raw command output, step-by-step logs, one-off chatter, facts a `grep` finds in the code, guesses. After every write: `scripts/mem-check.sh --repo .` must print `MEM-CHECK: PASS`.

## 3. Reflect From Traces (do not re-read raw logs)

Raw transcripts are mostly tool output; the decisions hide inside. Read a compiled trace instead:

```sh
T=<transcript.jsonl>      # Claude: ~/.claude/projects/<key>/<session>.jsonl
                          # Antigravity: <artifacts>/.system_generated/logs/transcript_full.jsonl
scripts/trace-view.sh full "$T" > "$SCRATCH/full.txt"   # lossless coordinate system
scripts/trace-view.sh ui "$SCRATCH/full.txt"            # 1. overview: turns + one line per tool call
scripts/trace-view.sh grep '<regex>' "$SCRATCH/full.txt" # 2. matches tagged by role, with block range
sed -n 'S,Ep' "$SCRATCH/full.txt"                       # 3. verbatim lines behind a pointer
```

- **Order is the method:** overview first, then search, then verbatim. Never load the full view whole.
- **Role decides meaning:** a match in `tool_call` is an intention, in `tool_result` an observation, in `thinking` a belief. Cite the observation, not the belief.
- **Failure ->** P1 `#critical` entry: root cause in `∵`, prevention in `∴`, `src:` = the `trace:` lines that show the failing observation.
- **Success ->** record only risky or suboptimal patterns that worked by luck (P1/P2).
- **Who reflects:** a `sonnet/medium` or stronger worker; a weaker reflector did not improve results in the source study. The reflector RETURNS proposed lines; the supervisor checks each pointer with `sed -n`, then appends. Reflector output is a claim, not memory.
- `trace:<session>:N-M` pointers stay valid: a transcript only grows, so earlier blocks keep their line numbers when recompiled.

## 4. Injection (both harnesses)

`scripts/mem-inject.sh` walks up from the workspace to the first `<meta>/memory/MEMORY.md` and injects it whole:
- **Claude Code:** `SessionStart` with no matcher -> runs on `startup`, `resume`, `clear` and `compact`, so memory returns after every compaction. Subagents get no `SessionStart`, so their context stays clean.
- **Antigravity:** `SessionStart` (`agy-start`) plus `PreInvocation` (`agy-invoke`). Antigravity has no compaction event: `agy-invoke` injects again only when the transcript holds a newer `CHECKPOINT` step than the last one it injected for (state in `<artifacts>/scratch/`). Subagent sessions are skipped.
- **Over budget:** the injected text ends with `[memory over budget ...]`. That notice is an order: consolidate (§5) before other work.
- Fail-open: a broken hook never blocks a session. Registration JSON: `references/format.md`.

## 5. Consolidate (over budget, or on owner request)

1. `cp <meta>/memory/MEMORY.md "$SCRATCH/before.md"`.
2. Dispatch ONE consolidator (`sonnet/medium`, brief in `references/format.md`) with write scope `<meta>/memory/` only. The main session does not write memory until it returns.
3. Four buckets: **keep** (all P0, live P1) · **archive** (finished entries, moved verbatim, one `## Archive` pointer per file) · **distill** (repeated pitfalls -> one `## Lessons` line citing existing evidence) · **prune** (stale, superseded or duplicate P2 only).
4. Gate: `scripts/mem-consolidate-check.sh --repo . "$SCRATCH/before.md" <meta>/memory/MEMORY.md` must print `CONSOLIDATE-CHECK: PASS (C1-C5)`:
   - C1 every P0 survives byte for byte · C2 grammar · C3 no fabricated or rewritten entry, lessons cite only known evidence · C4 every dropped P1 is in the archive, archive pointers resolve · C5 within budget.
5. FAIL -> reject the result, restore `before.md`, re-dispatch with the failing check quoted. Never truncate to fit.

## 6. Red Flags

| Symptom | Fix |
|---|---|
| Entry without `src:` or with a pointer nobody opened | Open it with `sed -n`; no evidence -> no entry |
| Agent writes P0 | Downgrade to P1; ask the owner |
| Reflector reads raw JSONL | Compile with `trace-view.sh`; overview first |
| Memory over budget, work continues | Consolidate first; the notice is an order |
| Same lesson in memory AND a skill | Keep it in one place; skills are edited only by humans |
| Memory used for session resume | That is `HANDOFF.md` (`/handoff`) |
