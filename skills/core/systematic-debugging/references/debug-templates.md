# Systematic Debugging Templates

## 1. Causal Genealogy Trace (Crash -> Patient Zero)
```markdown
- **Symptom / Crash site:** `<file:line>` — `<verbatim error>`
- **Corrupted value observed:** `<id/value>` (expected `<valid invariant>`)
- **Last writer (Patient Zero):** `<file:line>` — allowed `<invalid state>` because `<missing type/invariant>`
- **Separable mechanisms (if multi-fault):**
  1. Mechanism A: `<isolated flip proof>`
  2. Mechanism B: `<isolated flip proof>`
- **Fix at write site:** `<type-enforced change making invalid state unrepresentable>`
- **RED repro + mutant:** `<1s cmd>`
```

## 2. Verify-Before-Deleting Checklist
- [ ] Checked callers via `codegraph_callers` / AST search (not just literal grep).
- [ ] Checked reflection, serialization, test harnesses, and dynamic dispatch sites.
- [ ] Checked whether removing a cached field/index degrades complexity inside an outer loop.
- [ ] Confirmed a surviving mutant or dead-branch proof before deletion.
