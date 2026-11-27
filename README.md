# skills — Reusable, Verified Agentic Engineering Flake

A **100% project-agnostic, composable Nix flake** built with [`github:vic/yen`](https://yen.oeiuwq.com) and [`github:denful/flake-file`](https://github.com/denful/flake-file) providing battle-tested AI engineering skills, tiered agent rosters, deterministic guardrail hooks, POSIX `sh` verifier tools, and multi-harness adapters (Claude Code, Antigravity / Gemini CLI).

Every skill enforces **experiment-based development**, **oracle-first & mutation testing**, **type-enforced minimalism**, **strict time/retry caps**, and **linear isolated workspaces** — so agents reach measurable goals without hour-long deviations or unnecessary code.

## What Is Inside

| Layer | Contents |
|---|---|
| **Skills (`skills/`)** | 5 composable packs (`core`, `orchestration`, `craft`, `writing`, `discovery`) — 34 detailed skills, each with `SKILL.md`, `references/`, and executable POSIX `sh` `scripts/`. |
| **Tiered Agents (`agents/`)** | 21 specialized, tier-pinned agent definitions (`low`, `medium`, `high`, `xhigh`) + composable `_contracts/` fragments (`worker-contract`, `workspace-law`, `tracker-law`). |
| **Deterministic Hooks (`hooks/`)** | 9 parameterized guardrail hooks (`agent-tier-gate`, `agent-guard`, `evidence-gate`, `dev-principle`, `stop-gate`, `pre-compact`, `subagent-brief`, `load-direnv`, `budget`) configurable via env vars / kit settings. |
| **Rules & CLI (`rules/`, `bin/`, `memory/`)** | Process-safety & Nix-eval rules, `ai-run`/`ai-recall`/`ai-mine`/`ai-law`/`ai-gc` utilities, and clean `CLAUDE.md` / `RTK.md` templates. |
| **Yen Reusability (`lib/`)** | Pure-Nix **batteries**, typed **kits**, bundle **assemblies**, and **Home Manager module exports**, formally verified by Yen Datalog invariants + Lean 4 (`checks.<system>.yen-lean`). |

## Quickstart 1: Compose Inside a Yen Flake (Recommended)

Import any subset of kits from `inputs.skills.lib.kits` and bind them with a typed `yen.assembly`:

```nix
{ yen, inputs, ... }:
{
  imports = [ inputs.skills.lib.kits.full-stack ];

  yen.assembly.dev-ai = {
    kit = yen.kit.ai-full-stack;
    roles.user = {
      at = yen.kinds.user;
      settings = {
        metaDir = ".ai";
        vcs = "jj";
        contextWindow = 200000;
        skillPacks = [ "core" "orchestration" "craft" "writing" "discovery" ];
        agentPrefix = "ai";
        enableEvidenceGate = true;
        enableAntigravity = true;
      };
    };
  };
}
```

Or import individual kits (`core-skills`, `orchestration`, `craft`, `writing`, `discovery`, `agents`, `hooks`, `harness-claude`, `harness-antigravity`) or plug pure batteries (`inputs.skills.lib.batteries.*`) directly into your own Yen sinks.

## Quickstart 2: Use Directly in Any Home Manager Flake

```nix
{
  inputs.skills.url = "github:vic/skills"; # or local path

  outputs = { nixpkgs, home-manager, skills, ... }: {
    homeConfigurations.dev = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [
        skills.homeModules.default # installs skills, tiered agents, guardrail hooks, rules & ai-tools
      ];
    };
  };
}
```

## Verification

```sh
./scripts/verify-repo.sh          # Armed zero-leak, frontmatter, POSIX sh, and Yen style gate
nix eval --json .#tests.summary   # Pure-Nix Yen battery/kit/assembly test suite
nix flake check                   # Includes Lean 4 Yen certificate + flake-file + repo verification
```

## License

MIT — see [LICENSE](LICENSE).
