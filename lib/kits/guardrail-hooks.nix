# Yen kit: `ai-hooks` — parameterized deterministic guardrail hooks emitted to `agent-ext`.
{ yen, ... }:
let
  hooksBattery = import ../batteries/hooks.nix;
in
{
  yen.kits.ai-hooks = {
    slots.agent-ext =
      if yen.kinds ? user && yen.kinds.user.sinks ? agent-ext then
        yen.types.opt yen.types.sink yen.kinds.user.sinks.agent-ext
      else
        yen.types.sink;
    roles.user = {
      settings = {
        metaDir = yen.types.opt yen.types.str ".ai";
        contextWindow = yen.types.opt yen.types.int 200000;
        handoffPct = yen.types.opt yen.types.int 70;
        compactPct = yen.types.opt yen.types.int 90;
        stubMaxSec = yen.types.opt yen.types.int 1800;
        exemptAgentPrefixes = yen.types.opt yen.types.str "ai-";
        evidenceRegex = yen.types.opt yen.types.str ".+";
        skillsSourceNote = yen.types.opt yen.types.str "";
        enableTierGate = yen.types.opt yen.types.bool true;
        enableAgentGuard = yen.types.opt yen.types.bool true;
        enableEvidenceGate = yen.types.opt yen.types.bool true;
        enableDevPrinciple = yen.types.opt yen.types.bool true;
        enableStopGate = yen.types.opt yen.types.bool true;
        enablePreCompact = yen.types.opt yen.types.bool true;
        enableSubagentBrief = yen.types.opt yen.types.bool true;
        enableDirenv = yen.types.opt yen.types.bool true;
        enableBudget = yen.types.opt yen.types.bool false;
      };
      emit =
        { settings, slots, ... }:
        yen.emit slots.agent-ext (
          hooksBattery.record (
            {
              hooksDir = ../../hooks;
            }
            // settings
          )
        );
    };
  };
}
