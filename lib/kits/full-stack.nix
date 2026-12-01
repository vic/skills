# Yen bundle kit: `ai-full-stack` — composes skills, tiered agents, guardrail hooks, rules,
# Claude Code harness, and Antigravity harness into ONE reusable assembly via native `parts`.
{ yen, ... }:
let
  allPacks = [
    "core"
    "orchestration"
    "craft"
    "writing"
    "discovery"
  ];
  allTiers = [
    "low"
    "medium"
    "high"
    "xhigh"
  ];
in
{
  imports = [
    ./skills-pack.nix
    ./agents-roster.nix
    ./guardrail-hooks.nix
    ./rules-and-tools.nix
    ./harness-claude.nix
    ./harness-antigravity.nix
  ];

  yen.kits.ai-full-stack = {
    roles.user.settings = {
      packs = yen.types.opt (yen.types.listOf yen.types.str) allPacks;
      exclude = yen.types.opt (yen.types.listOf yen.types.str) [ ];
      tiers = yen.types.opt (yen.types.listOf yen.types.str) allTiers;
      prefix = yen.types.opt yen.types.str "ai-";
      extraTools = yen.types.opt (yen.types.listOf yen.types.str) [ ];
      extraSkills = yen.types.opt (yen.types.listOf yen.types.str) [ ];
      metaDir = yen.types.opt yen.types.str ".ai";
      contextWindow = yen.types.opt yen.types.int 200000;
      enableEvidenceGate = yen.types.opt yen.types.bool true;
      enableClaude = yen.types.opt yen.types.bool true;
      enableAntigravity = yen.types.opt yen.types.bool true;
    };

    parts =
      { roles, ... }:
      {
        skills = yen.kits.ai-skills {
          user = {
            inherit (roles.user) at;
            settings = {
              inherit (roles.user.settings) packs exclude;
            };
          };
        };
        agents = yen.kits.ai-agents {
          user = {
            inherit (roles.user) at;
            settings = {
              inherit (roles.user.settings)
                tiers
                prefix
                extraTools
                extraSkills
                ;
            };
          };
        };
        hooks = yen.kits.ai-hooks {
          user = {
            inherit (roles.user) at;
            settings = {
              inherit (roles.user.settings) metaDir contextWindow enableEvidenceGate;
            };
          };
        };
        rules-tools = yen.kits.ai-rules-tools {
          user.at = roles.user.at;
        };
        claude = yen.kits.ai-harness-claude {
          user = {
            inherit (roles.user) at;
            settings.enable = roles.user.settings.enableClaude;
          };
        };
        antigravity = yen.kits.ai-harness-antigravity {
          user = {
            inherit (roles.user) at;
            settings.enable = roles.user.settings.enableAntigravity;
          };
        };
      };
  };
}
