# Nix Evaluation & Build Safety

Cap every `nix eval`, `nix build`, and `nix flake check` command with an explicit wall timeout and memory ceiling so runaway evaluations cannot OOM the host:

```sh
timeout "${AI_NIX_TIMEOUT:-300}" systemd-run --user --scope -q -p "MemoryMax=${AI_NIX_MEM_MAX:-12G}" nix <subcommand> ...
```

On systems without `systemd-run`, enforce `timeout` plus `ulimit -v` where appropriate. Never run uncapped parallel `nix build` storms (cap concurrent heavy builds to `<= 3`).
