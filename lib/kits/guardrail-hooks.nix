# Yen kit: `ai-hooks` — parameterized deterministic guardrail hooks emitted to `agent-ext`.
{ yen, ... }:
let
  inherit (yen.lib)
    all
    same
    str
    int
    bool
    ;
  hooksBattery = import ../batteries/hooks.nix;
  kit = yen.kit.ai-hooks;
  isUser = all [
    yen.kinds.member
    (s: same (s.kit or null) kit && s.role == "user")
  ];
in
{
  yen.kit.ai-hooks = {
    roles.user.interface = {
      metaDir = {
        type = str;
        default = ".ai";
      };
      contextWindow = {
        type = int;
        default = 200000;
      };
      handoffPct = {
        type = int;
        default = 70;
      };
      compactPct = {
        type = int;
        default = 90;
      };
      stubMaxSec = {
        type = int;
        default = 1800;
      };
      exemptAgentPrefixes = {
        type = str;
        default = "ai-";
      };
      evidenceRegex = {
        type = str;
        default = ".+";
      };
      skillsSourceNote = {
        type = str;
        default = "";
      };
      enableTierGate = {
        type = bool;
        default = true;
      };
      enableAgentGuard = {
        type = bool;
        default = true;
      };
      enableEvidenceGate = {
        type = bool;
        default = true;
      };
      enableDevPrinciple = {
        type = bool;
        default = true;
      };
      enableStopGate = {
        type = bool;
        default = true;
      };
      enablePreCompact = {
        type = bool;
        default = true;
      };
      enableSubagentBrief = {
        type = bool;
        default = true;
      };
      enableDirenv = {
        type = bool;
        default = true;
      };
      enableBudget = {
        type = bool;
        default = false;
      };
    };
  };

  yen.kit.ai-hooks.aspects.user = {
    at = isUser;
    agent-ext =
      { member, ... }:
      hooksBattery.record (
        {
          hooksDir = ../../hooks;
        }
        // member.settings
      );
  };
}
