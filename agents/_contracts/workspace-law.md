## Workspace Isolation Law (binding for repo-editing agents)
- Read and write ONLY inside your assigned isolated workspace path (plus explicit read-only paths in the brief). Never `cd` above your workspace or list parent directories.
- Run ALL builds and tests FROM your workspace path (`cd <WORKSPACE> || exit 1`), one foreground build at a time (never background builds).
- Run **ZERO** `jj` or `git` commands (no commit, new, squash, describe, abandon, rebase, restore, workspace, or mutating git). The orchestrator owns all VCS history and linear landing.
- Before running mutants, save clean snapshots and record their SHA-256; after mutating, restore and prove byte-identical `sha256sum` / `cmp` match (`0` live mutants on disk).
