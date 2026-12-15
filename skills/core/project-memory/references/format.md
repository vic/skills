# project-memory reference

## 1. New memory file

Create `<meta>/memory/MEMORY.md` with exactly this text, then run `scripts/mem-check.sh --repo .`:

```markdown
# MEMORY
<!-- One line per entry: - [YYYY-MM-DD] [P|status|actor|#tags] **headline** ∵ cause ∴ action src: pointer -->

## Constraints

## Active

## Lessons

## Archive
```

## 2. Entry examples

```markdown
## Constraints
- [2026-01-10] [P0|active|User|#vcs] **Use jj for every VCS write** ∵ owner rule, git commits break the linear log ∴ never run git commit src: AGENTS.md:40

## Active
- [2026-01-12] [P1|active|Agent|#build#critical] **Cap every nix eval at 300 s** ∵ an uncapped eval looped and froze the shared host ∴ prefix timeout 300 src: trace:4b00a593:812-840, rev:9f3c2e1
- [2026-01-12] [P1|active|Joint|#api] **Errors cross the API as values** ∵ panics in handlers dropped connections (option rejected: catch-all middleware) ∴ return Result from every handler src: src/api/mod.rs:20-48

## Lessons
- [2026-02-01] [P1|lesson|Agent|#tests] **A test that never fails proves nothing** ∵ three green suites hid live bugs ∴ ship each check with a mutant that must fail src: trace:77aa01:120-160, trace:9c84b0:44-61

## Archive
- [2026-02-01] [P2|archived-ref|Joint|#archive] **Bootstrap phase notes (Jan 2026)** ∵ phase closed ∴ read the archive when touching bootstrap src: vic/memory/archive/2026-01-bootstrap.md
```

Tags: lowercase, chained without spaces (`#build#critical`). `#critical` marks an entry that came from a failure.

## 3. Hook registration

The skill is installed at `<skills-dir>/project-memory/`; use the absolute script path.

Claude Code (`settings.json`), no matcher, so it also runs after compaction:

```json
{ "hooks": { "SessionStart": [ { "hooks": [
  { "type": "command", "command": "<skills-dir>/project-memory/scripts/mem-inject.sh claude" } ] } ] } }
```

Antigravity (`~/.gemini/config/hooks.json`, or a project `.agents/hooks.json`), one named hook:

```json
{ "project-memory": {
    "SessionStart":  [ { "type": "command", "command": "<skills-dir>/project-memory/scripts/mem-inject.sh agy-start" } ],
    "PreInvocation": [ { "type": "command", "command": "<skills-dir>/project-memory/scripts/mem-inject.sh agy-invoke" } ] } }
```

Verify on a scratch project: put one P0 entry with a fact the model cannot guess, ask in print mode
"without tools, what does project memory say about X", then repeat with the hook disabled. The answer must
flip (fact -> unknown). A small model can ignore injected context when the session already carries much
hook output: run the check on the model tier you use.

## 4. Reflector brief (sonnet/medium)

```text
PURPOSE: propose project-memory entries from one finished task.
INPUT: full view at <path> (compiled by trace-view.sh), task outcome <pass|fail + evidence>, current MEMORY.md.
METHOD: 1) trace-view.sh ui <full> 2) trace-view.sh grep '<regex>' <full> on the decision points 3) sed -n 'S,Ep' <full> for each claim.
WRITE NOTHING. RETURN <= 5 lines, each in the exact entry grammar, section named before each line.
  fail -> P1 #critical: root cause (∵), prevention (∴), src: trace:<session>:S-E of the failing observation.
  pass -> only risky or lucky patterns. No entry is a valid answer.
REJECT: entries already in MEMORY.md, facts grep finds in code, anything cited only from a thinking block.
```

## 5. Consolidator brief (sonnet/medium)

```text
PURPOSE: bring <meta>/memory/MEMORY.md under budget (<= 120 lines, <= 12000 bytes) without losing rules.
SCOPE: write only <meta>/memory/MEMORY.md and <meta>/memory/archive/. Read anything.
STEPS: 1) count lines, bytes, entries per section.
       2) keep every P0 byte for byte; keep live P1.
       3) move finished entries verbatim to archive/<YYYY-MM>-<topic>.md (header: date + covered range);
          add one ## Archive pointer per archive file.
       4) merge repeated pitfalls into one ## Lessons line that cites the evidence pointers they already had.
       5) drop stale, superseded, duplicate P2 entries.
GATE: scripts/mem-consolidate-check.sh --repo . <before.md> <meta>/memory/MEMORY.md -> CONSOLIDATE-CHECK: PASS.
RETURN: size before -> after, archive files made, lessons made, entries dropped, gate output verbatim.
NEVER: reword an entry, invent a date, cause or pointer, truncate to fit.
```

## 6. Sources and measured numbers

- Hot file, one-line causal entries, P0/P1/P2, budget-triggered consolidation in a subagent, critic C1-C5, re-injection after compaction: AGYmem (NSPbuilder/AGYmem). Here the critic is mechanical, P0 is owner-only, and every entry carries evidence.
- Compiled trace views with one shared line-number system and progressive disclosure (overview, search, verbatim): "View-oriented Conversation Compiler for Agent Trace Analysis", arXiv:2603.29678v3. Reflection on compiled views beat raw JSON on AppWorld in every model pairing, with about one third to one half of the reflector tokens and smaller memory (12.0K chars for the best pairing). A Haiku reflector did not raise pass rates there.
- trace-view.sh on 40 Claude Code transcripts: 599 MB raw -> 48 MB full view -> 8.5 MB ui view; on 60 Antigravity transcripts: 39 MB -> 37 MB -> 2.1 MB. All ui pointers resolved to block boundaries; every line of every full view was a header, indented content or empty.
