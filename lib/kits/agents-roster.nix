# Yen kit: `ai-agents` — tiered agent definitions with configurable prefix, extra tools/skills, and contracts.
{ yen, ... }:
let
  agentsBattery = import ../batteries/agents.nix;
in
{
  yen.kits.ai-agents.roles.user = {
    settings = {
      tiers = yen.types.opt (yen.types.listOf yen.types.str) agentsBattery.allTiers;
      prefix = yen.types.opt yen.types.str "ai-";
      extraTools = yen.types.opt (yen.types.listOf yen.types.str) [ ];
      extraSkills = yen.types.opt (yen.types.listOf yen.types.str) [ ];
      contracts = yen.types.opt (yen.types.listOf yen.types.str) [
        "worker-contract"
        "workspace-law"
        "tracker-law"
      ];
    };
    agent-ext =
      { settings, ... }:
      agentsBattery.select {
        root = ../../agents;
        inherit (settings)
          tiers
          prefix
          extraTools
          extraSkills
          contracts
          ;
      };
  };
}
