# Yen kit: `ai-agents` — tiered agent definitions with configurable prefix, extra tools/skills, and contracts.
{ types, ... }:
let
  agentsBattery = import ../batteries/agents.nix;
in
{
  yen.kits.ai-agents.roles.user = {
    settings = {
      tiers = types.opt (types.listOf types.str) agentsBattery.allTiers;
      prefix = types.opt types.str "ai-";
      extraTools = types.opt (types.listOf types.str) [ ];
      extraSkills = types.opt (types.listOf types.str) [ ];
      contracts = types.opt (types.listOf types.str) [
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
