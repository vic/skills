# Core Engineering Skills Mandate

Invoke these skills via the Skill tool before acting (skipping a skill because a task looks small is the exact failure mode this rule exists to stop):

- `engineering-laws`: first, in every session and subagent.
- `pie`: before any design, spec, dispatch brief, agent split, or boundary refactor (Purpose -> Interactions -> Elements).
- `probes`: before any optimization, benchmark, bug hunt, or trusting a prior number (experiment & ablation first).
- `oracle`: before writing code or accepting a "green" claim (RED check + armed negative control + mutant + clean-restore SHA).
- `jj` & `workspace`: before any VCS operation or parallel editing dispatch (isolated workspaces, linear history, zero mutating `git`).
- `design-impl-workflow`: for multi-role design, dispatch, perf gating, and audit workflows.
