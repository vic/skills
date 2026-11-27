# Yen kit: `ai-hooks` — parameterized deterministic guardrail hooks emitted to `agent-ext`.
{ types, ... }:
let
  hooksBattery = import ../batteries/hooks.nix;
in
{
  yen.kits.ai-hooks.roles.user = {
    settings = {
      metaDir = types.opt types.str ".ai";
      contextWindow = types.opt types.int 200000;
      handoffPct = types.opt types.int 70;
      compactPct = types.opt types.int 90;
      stubMaxSec = types.opt types.int 1800;
      exemptAgentPrefixes = types.opt types.str "ai-";
      evidenceRegex = types.opt types.str ".+";
      skillsSourceNote = types.opt types.str "";
      enableTierGate = types.opt types.bool true;
      enableAgentGuard = types.opt types.bool true;
      enableEvidenceGate = types.opt types.bool true;
      enableDevPrinciple = types.opt types.bool true;
      enableStopGate = types.opt types.bool true;
      enablePreCompact = types.opt types.bool true;
      enableSubagentBrief = types.opt types.bool true;
      enableDirenv = types.opt types.bool true;
      enableBudget = types.opt types.bool false;
    };
    agent-ext =
      { settings, ... }:
      hooksBattery.record (
        {
          hooksDir = ../../hooks;
        }
        // settings
      );
  };
}
