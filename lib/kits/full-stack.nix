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
    slots = {
      agent-ext =
        if yen.kinds ? user && yen.kinds.user.sinks ? agent-ext then
          yen.types.opt yen.types.sink yen.kinds.user.sinks.agent-ext
        else
          yen.types.sink;
      claude =
        if yen.kinds ? user && yen.kinds.user.sinks ? claude then
          yen.types.opt (yen.types.maybe yen.types.sink) yen.kinds.user.sinks.claude
        else
          yen.types.maybe yen.types.sink;
    };

    roles.user = {
      settings = {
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
      invariant = [
        (
          { U }:
          {
            message = "`ai-full-stack` requires `ai-skills` on the bound scope";
            bad = U;
            pos = [ (yen.facts.has yen.kits.ai-full-stack.roles.user U) ];
            neg = [ (yen.facts.has yen.kits.ai-skills.roles.user U) ];
          }
        )
        (
          { U }:
          {
            message = "`ai-full-stack` requires `ai-harness-claude` on the bound scope";
            bad = U;
            pos = [ (yen.facts.has yen.kits.ai-full-stack.roles.user U) ];
            neg = [ (yen.facts.has yen.kits.ai-harness-claude.roles.user U) ];
          }
        )
      ];
    };

    parts =
      { roles, slots, ... }:
      {
        skills = yen.kits.ai-skills.bind { inherit (slots) agent-ext; } {
          user = {
            inherit (roles.user) at;
            settings = {
              inherit (roles.user.settings) packs exclude;
            };
          };
        };
        agents = yen.kits.ai-agents.bind { inherit (slots) agent-ext; } {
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
        hooks = yen.kits.ai-hooks.bind { inherit (slots) agent-ext; } {
          user = {
            inherit (roles.user) at;
            settings = {
              inherit (roles.user.settings) metaDir contextWindow enableEvidenceGate;
            };
          };
        };
        rules-tools = yen.kits.ai-rules-tools.bind { inherit (slots) agent-ext; } {
          user.at = roles.user.at;
        };
        claude = yen.kits.ai-harness-claude.bind { inherit (slots) agent-ext claude; } {
          user = {
            inherit (roles.user) at;
            settings.enable = roles.user.settings.enableClaude;
          };
        };
        antigravity = yen.kits.ai-harness-antigravity.bind { inherit (slots) agent-ext; } {
          user = {
            inherit (roles.user) at;
            settings.enable = roles.user.settings.enableAntigravity;
          };
        };
      };
  };
}
