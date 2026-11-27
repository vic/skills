# skills — Reusable, Verified Agentic Engineering Flake

A **100% project-agnostic, composable Nix flake** built with [`github:vic/yen`](https://yen.oeiuwq.com) and [`github:denful/flake-file`](https://github.com/denful/flake-file) providing battle-tested AI engineering skills, tiered agent rosters, deterministic guardrail hooks, POSIX `sh` verifier tools, and multi-harness adapters (Claude Code, Antigravity / Gemini CLI).

Every skill enforces **experiment-based development**, **oracle-first & mutation testing**, **type-enforced minimalism**, **strict time/retry caps**, and **linear isolated workspaces** — so agents reach measurable goals without hour-long deviations or unnecessary code.

## What Is Inside

| Layer | Contents |
|---|---|
| **Skills (`skills/`)** | 5 composable packs (`core`, `orchestration`, `craft`, `writing`, `discovery`) — **49 detailed skills**, each with `SKILL.md`, `references/`, and executable POSIX `sh` `scripts/`. |
| **Tiered Agents (`agents/`)** | **21 specialized, tier-pinned agents** (`low`, `medium`, `high`, `xhigh`) + composable `_contracts/` fragments (`worker-contract`, `workspace-law`, `tracker-law`). |
| **Deterministic Hooks (`hooks/`)** | **9 parameterized guardrail hooks** (`agent-tier-gate`, `agent-guard`, `evidence-gate`, `dev-principle`, `stop-gate`, `pre-compact`, `subagent-brief`, `load-direnv`, `budget`) configurable via env vars or Yen kit settings. |
| **Rules & CLI (`rules/`, `bin/`, `memory/`)** | Process-safety, Nix-eval, and core-skills rules; `ai-run`, `ai-recall`, `ai-mine`, `ai-law`, `ai-gc` utilities; and clean `CLAUDE.md` / `RTK.md` memory templates. |
| **Yen Reusability (`lib/`)** | **5 pure-Nix batteries**, **7 typed Yen kits** (including `ai-full-stack` bundle via `adds`), **Home Manager module exports**, and **Lean 4–certified Yen Datalog invariants** (`checks.<system>.yen-lean`). |

## Quickstart 1: Compose Inside a Yen Flake (Recommended)

Import the `full-stack` bundle kit (or any subset of individual kits) from `inputs.skills.lib.kits` and bind it with a typed `yen.assembly`:

```nix
{ yen, inputs, ... }:
{
  imports = [ inputs.skills.lib.kits.full-stack ];

  yen.assembly.dev-ai = {
    kit = yen.kit.ai-full-stack;
    roles.user = {
      at = yen.kinds.user;
      settings = {
        packs = [ "core" "orchestration" "craft" "writing" "discovery" ];
        tiers = [ "low" "medium" "high" "xhigh" ];
        prefix = "ai-";
        metaDir = ".ai";
        contextWindow = 200000;
        enableEvidenceGate = true;
        enableClaude = true;
        enableAntigravity = true;
      };
    };
  };
}
```

Or import individual kits from `inputs.skills.lib.kits`:
- `skills-pack` (`yen.kit.ai-skills`)
- `agents-roster` (`yen.kit.ai-agents`)
- `guardrail-hooks` (`yen.kit.ai-hooks`)
- `rules-and-tools` (`yen.kit.ai-rules-tools`)
- `harness-claude` (`yen.kit.ai-harness-claude`)
- `harness-antigravity` (`yen.kit.ai-harness-antigravity`)
- `full-stack` (`yen.kit.ai-full-stack` bundle kit composing all six via `adds`)

Or plug pure-Nix batteries (`inputs.skills.lib.batteries.{skills,agents,hooks,claude,antigravity}`) directly into your own Yen sinks.

## Quickstart 2: Use Directly in Any Home Manager Flake

```nix
{
  inputs.skills.url = "github:vic/skills"; # or local path

  outputs = { nixpkgs, home-manager, skills, ... }: {
    homeConfigurations.dev = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [
        skills.homeModules.default # skills + tiered agents + hooks + rules + ai-tools
        # or: skills.homeModules.claude / skills.homeModules.antigravity / skills.homeModules.skillsOnly
        # or: skills.homeModules.mkHomeModule { packs = [ "core" "craft" ]; agentPrefix = "team-"; }
      ];
    };
  };
}
```

## Verification

```sh
./scripts/verify-repo.sh          # Armed zero-leak, frontmatter, POSIX sh, and Yen style gate
nix eval --json .#tests.summary   # Pure-Nix Yen battery, kit, and reference assembly test suite
nix run .#write-flake             # Regenerate flake.nix from modules/flake-file.nix via denful/flake-file
nix flake check                   # Lean 4 Yen certificate + flake-file drift check + repo verification
```

## License

MIT — see [LICENSE](LICENSE).
