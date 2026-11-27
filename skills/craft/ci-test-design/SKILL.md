---
name: ci-test-design
description: CI & test suite architecture law (ALL projects) — four-tier test taxonomy (public-api, internal-api, deprecated, deadbugs), zero-drift test reorganization hash invariant, test-only helper hygiene, positive harness controls, and core-vs-leverage focus. Use when organizing, refactoring, or auditing CI and test suites.
---

# CI & TEST SUITE ARCHITECTURE LAW (global)

**Assets in this skill:**
- `scripts/test-reorg-guard.sh` — captures and diffs sorted passing-test lists (plus SHA-256) before and after any test reorganization to prove **zero test drift**.

---

## 1. Four-Tier Test Taxonomy
Partition suites cleanly by stability contract so refactoring never collides with public guarantees:
1. **`public-api/`:** Documented public surface ONLY — written as clean, idiomatic user examples. Breaking a test here is a breaking API change.
2. **`internal-api/`:** Undocumented internal mechanics — freely refactorable alongside internal redesigns.
3. **`deprecated/`:** Legacy tests carved out from mixed files (preserving exact test names until deprecation completes).
4. **`deadbugs/`:** Locked regression tests for closed bugs — untouched once added (proves fixed bugs stay dead).

## 2. Zero-Drift Reorganization Invariant
Before moving, splitting, or renaming test files:
1. Capture the sorted passing-test list with `scripts/test-reorg-guard.sh snapshot --cmd "<list-cmd>" --out /tmp/tests-before.txt`.
2. Reorganize without mixing behavioral edits.
3. Verify zero missing/renamed tests with `scripts/test-reorg-guard.sh verify --before /tmp/tests-before.txt --cmd "<list-cmd>"`.

## 3. Harness Hygiene & Leverage
- **Positive harness control:** Every new test runner/discovery harness MUST prove it executes known tests (never trust a silent `0/0 PASS`).
- **Test-only helper gating:** Gate test utilities behind conditional test compilation (`#[cfg(test)]`, test-only targets) instead of blanket dead-code lint suppressions. Audit and remove stale `ignore`/`skip` flags on tests that already pass.
- **Core-vs-leverage check:** Do not churn an already clean, tight core module for marginal LOC wins when real product leverage sits in templates, examples, and tests.
