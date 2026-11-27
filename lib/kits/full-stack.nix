# Yen bundle kit: `ai-full-stack` — composes skills, tiered agents, guardrail hooks, rules,
# Claude Code harness, and Antigravity harness into ONE reusable assembly via native `parts`.
{ yen, types, ... }:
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
      packs = types.opt (types.listOf types.str) allPacks;
      exclude = types.opt (types.listOf types.str) [ ];
      tiers = types.opt (types.listOf types.str) allTiers;
      prefix = types.opt types.str "ai-";
      extraTools = types.opt (types.listOf types.str) [ ];
      extraSkills = types.opt (types.listOf types.str) [ ];
      metaDir = types.opt types.str ".ai";
      contextWindow = types.opt types.int 200000;
      enableEvidenceGate = types.opt types.bool true;
      enableClaude = types.opt types.bool true;
      enableAntigravity = types.opt types.bool true;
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
