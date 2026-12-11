# Yen kit: `ai-skills` — composable skill pack selection emitted to the user's `agent-ext` sink.
{ yen, ... }:
let
  skillsBattery = import ../batteries/skills.nix;
  allPacks = [
    "core"
    "orchestration"
    "craft"
    "writing"
    "discovery"
  ];
in
{
  yen.kits.ai-skills = {
    slots.agent-ext =
      if yen.kinds ? user && yen.kinds.user.sinks ? agent-ext then
        yen.types.opt yen.types.sink yen.kinds.user.sinks.agent-ext
      else
        yen.types.sink;
    roles.user = {
      settings = {
        packs = yen.types.opt (yen.types.listOf yen.types.str) allPacks;
        exclude = yen.types.opt (yen.types.listOf yen.types.str) [ ];
      };
      emit =
        { settings, slots, ... }:
        yen.emit slots.agent-ext (
          skillsBattery.select {
            root = ../../skills;
            inherit (settings) packs exclude;
          }
        );
    };
  };
}
