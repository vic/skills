# Yen kit: `ai-agents` — tiered agent definitions with configurable prefix, extra tools/skills, and contracts.
{ yen, ... }:
let
  agentsBattery = import ../batteries/agents.nix;
in
{
  yen.kits.ai-agents = {
    slots.agent-ext =
      if yen.kinds ? user && yen.kinds.user.sinks ? agent-ext then
        yen.types.opt yen.types.sink yen.kinds.user.sinks.agent-ext
      else
        yen.types.sink;
    roles.user = {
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
      emit =
        { settings, slots, ... }:
        yen.emit slots.agent-ext (
          agentsBattery.select {
            root = ../../agents;
            inherit (settings)
              tiers
              prefix
              extraTools
              extraSkills
              contracts
              ;
          }
        );
    };
  };
}
