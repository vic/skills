---
name: systematic-debugging
description: Scientific root-cause debugging law (ALL projects) — tripartite root decomposition, backward causal genealogy to patient zero, <1s MINREPRO shrinking, 1-variable flip tables, trace-with-IDs over theorizing, and verify-before-deleting checks. Use on ANY bug, test failure, crash, memory/perf anomaly, or whenever tempted to patch a symptom.
---

# SYSTEMATIC DEBUGGING LAW (global)

**Core thesis:** *Never patch a symptom at the crash or read site. Hunt backwards to "patient zero" — the first violated invariant at its write site — and make that invalid state unrepresentable.*

**Assets in this skill:**
- `references/debug-templates.md` — tripartite root decomposition sheet, causal genealogy log, and verify-before-deleting checklist.
- `scripts/shrink-check.sh` — verifies a minimal reproducer runs in `< 1 s`, deterministically fails with the exact target signature, and preserves the error class across shrink steps.

---

## 1. The 6-Step Scientific Root-Cause Loop

1. **Reproduce deterministically (`< 1 s` `MINREPRO`):** Shrink the failing case smaller than the goal (e.g., `0.01 s` repro >> `80 s` suite), verifying error-class preservation via `scripts/shrink-check.sh`. Check pristine-HEAD parity if a toolchain/stack threshold suddenly tripped.
2. **Isolate 1 variable (Flip Table):** Build an equivalent PASS/FAIL twin differing in ONE variable per row to pinpoint the responsible layer BEFORE forming any theory.
3. **Trace with IDs, never theorize in circles:** On your 3rd *"maybe it's X"* without new data -> **STOP**, print raw state with unique instance/slot IDs (not ambiguous tags) at the exact failure site. Never trust heuristic error-classifier histograms.
4. **Tripartite Root Decomposition:** When fixing one symptom repeatedly triggers another, stop treating it as a single bug. Decompose into separable mechanisms (e.g., registration miss vs. traversal bug vs. unbounded growth) and falsify each independently.
5. **Backward Causal Genealogy to "Patient Zero":** Trace backward from crash/wrong-output -> first corrupted read -> **the write site that created invalid data**. Fix THAT invariant in types so invalid data cannot be constructed.
6. **Falsify with a 1-run prototype, then revert:** Test your hypothesis with the smallest falsifiable experiment, revert EVERY temporary trace/prototype byte-identical, write a RED test + compiling product-site mutant, and re-verify green.

## 2. Verify "Unused" Before Cutting
Never delete a seemingly redundant field, cache, or helper based on static grep alone: check tests, implicit runtime/inheritance consumers, AND algorithmic complexity impact (removing a cached structural shortcut can silently turn $O(1)$ into $O(n)$ inside an outer loop).
