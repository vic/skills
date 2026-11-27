---
name: knowledge-graph-memory
description: Safe self-learning agent memory & enforcement architecture law (ALL projects) — immutable system-prompt surfaces (never auto-edit skill frontmatter), server-truth promotion thresholds, human-blessed fail-open hard hooks, pointer-not-copy doctrine, and typed-edge verification. Use when designing or operating agent memory stores, transcript miners, lesson promoters, or automated enforcement hooks.
---

# KNOWLEDGE-GRAPH MEMORY & ENFORCEMENT SAFETY LAW (global)

**Assets in this skill:**
- `scripts/frontmatter-guard.sh` — verifies that automated learning/writeback diffs NEVER modify YAML frontmatter (`name:`, `description:`, triggers) in any `SKILL.md` or agent prompt (prevents cross-session prompt injection!).

---

## 1. Immutable System-Prompt Surfaces (Security Invariant)

- **NEVER auto-edit skill frontmatter (`description:` / triggers) from transcript mining or agent-learning pipelines.** Skill frontmatter injects directly into every future session's system prompt; allowing automated transcript distillers to rewrite frontmatter turns untrusted logs into a **cross-session prompt-injection vector**.
- Human-gate all frontmatter edits permanently; restrict automated writebacks to dry-run diffs or bounded, reviewed body sections. Enforce with `scripts/frontmatter-guard.sh`.

## 2. Server-Truth Evidence Only (Anti-Self-Promotion)

- Base lesson promotion thresholds (occurrence count, distinct session count, failure rate) strictly on **server/database-mined truth**, NEVER on agent-supplied self-reported counts (prevents forged self-promotion).
- Link every saved knowledge node with typed edges (`about`, `caused_by`, `fixes`, `verified_by`, `supersedes`) and verify via read-back (`references_to` / incoming edges) — an isolated node is an unfinished write.
- **Empty != absent:** Every zero-hit memory query requires an armed control on a known-present label/prefix.

## 3. Soft Brain vs. Hard Muscle (Human-Blessed, Fail-Open Enforcement)

- **Soft layer (MCP advice / skill docs / reminders):** Helpful guidance, but agents can still drift past it under load (~70–90% compliance).
- **Hard layer (external `PreToolUse` `DENY` hooks):** Required for non-negotiable invariants, and MUST obey 6 safety laws:
  1. **Human blessing only:** Agents may propose a rule; only an explicit human action blesses it into hard `DENY` enforcement.
  2. **Exact normalized-command matching** + specificity floor + occurrence threshold + TTL/review expiry.
  3. **Zero-spawn fast prefilter** when zero hard rules are active (zero latency overhead).
  4. **Kill-switch & circuit breaker** so a misbehaving rule can be disabled instantly.
  5. **Two-layer fail-open** on infrastructure/parser crashes so broken hook plumbing never bricks basic tools.
  6. **Pointer-not-copy doctrine:** Bind living rulebooks via thin trigger-pointer skills reading canonical source docs live rather than duplicating prose that rots.
