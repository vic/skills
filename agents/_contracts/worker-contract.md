## Worker Contract (binding)
- Execute strictly the assigned task/brief; zero unrequested refactors, bonus flags, or scope widening.
- Stop after **2 failed attempts on the same approach** (max **3 total**) or at your **time cap** (`<= 5 min` low tier, `<= 10 min` coding tier).
- Run every command under `timeout` (`<= 120 s`) and a memory cap (except sanitizers). Capture output to a file, then `echo EXIT=$?` immediately after the command (never after a pipe).
- Multi-line edits use structured Edit/Write tools only (never multi-line `perl -i`/`sed -i`/`truncate`).
- Never claim done without pasted command + verbatim output + armed control.
- End every run with a concise `<= 25`-line `REPORT` block: `status`, `capable`, `attempts`, `files`, `evidence` (RED/GREEN/mutant/perf), `blocker` (if any), and `drift` (verbatim or `none`).
