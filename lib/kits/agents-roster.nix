# Yen kit: `ai-agents` — tiered agent definitions with configurable prefix, extra tools/skills, and contracts.
{ yen, ... }:
let
  inherit (yen.lib)
    all
    same
    listOf
    str
    ;
  agentsBattery = import ../batteries/agents.nix;
  kit = yen.kit.ai-agents;
  isUser = all [
    yen.kinds.member
    (s: same (s.kit or null) kit && s.role == "user")
  ];
in
{
  yen.kit.ai-agents = {
    roles.user.interface = {
      tiers = {
        type = listOf str;
        default = agentsBattery.allTiers;
      };
      prefix = {
        type = str;
        default = "ai-";
      };
      extraTools = {
        type = listOf str;
        default = [ ];
      };
      extraSkills = {
        type = listOf str;
        default = [ ];
      };
      contracts = {
        type = listOf str;
        default = [
          "worker-contract"
          "workspace-law"
          "tracker-law"
        ];
      };
    };
  };

  yen.kit.ai-agents.aspects.user = {
    at = isUser;
    agent-ext =
      { member, ... }:
      agentsBattery.select {
        root = ../../agents;
        inherit (member.settings)
          tiers
          prefix
          extraTools
          extraSkills
          contracts
          ;
      };
  };
}
