---
name: backend-first-architecture
description: Backend-first product architecture law (ALL projects) — finish backend capabilities, schema-once design, deterministic domain-native indexing, ingestion text-integrity checks, and first-class licensing/provenance metadata BEFORE lifting the UI implementation gate. Use when planning full-stack, data-heavy, or search/indexing applications.
---

# BACKEND-FIRST ARCHITECTURE LAW (global)

**Assets in this skill:**
- `references/backend-readiness-gate.md` — binary pre-UI readiness gate covering schema completeness, indexing/storage efficiency, ingestion integrity, and provenance/licensing APIs.

---

## 1. Backend-Complete, Schema-Once Gate Before UI
- Complete core backend capabilities, unified data schemas (modeling all planned features up front to avoid painful migrations), and server-side routing/metadata (adaptive viewport routing, SPA fallback, OG/meta tags, attribution endpoints) **BEFORE** lifting the UI implementation gate.
- UI built against half-formed schemas forces double rework across API, state, and components.

## 2. Deterministic Domain-Native Indexing Before Heavy ML/Infra
- Under tight RAM, disk, latency, or static-binary budgets, exhaust **deterministic domain-native indexing** (canonical IDs, lemma/stem/root reverse indexes, external-content FTS) before introducing heavy neural embeddings or vector daemons.
- Audit storage fragmentation: collapsing sparse per-partition index shards and using external-content FTS (avoiding duplicate text-body copies) routinely reclaims 25%+ disk with zero precision loss.

## 3. Verify Third-Party Ingestion Text Integrity First
- Always inspect extracted raw text from external formats (e.g., PDF glyph-positioned text layers that silently drop all inter-word spaces) BEFORE writing downstream parsers or tokenizers. Prefer native plain-text or structured upstream sources.

## 4. First-Class Provenance, Licensing & Equal-Power UX Boundaries
- Model per-source license tiers, citations, and attribution metadata in backend APIs from day one.
- Enforce a crisp product boundary between **factual corpus tooling** (search, cross-references, structural metrics, linked primary sources) and **authored opinion/prescription**.
- When UI starts, deliver **equal functional power** on constrained mobile/touch devices via leaner chrome and progressive disclosure (never a dumbed-down mobile tier), backed by one frozen typography-led design stylesheet.
