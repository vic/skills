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
  yen.kits.ai-skills.roles.user = {
    settings = {
      packs = yen.types.opt (yen.types.listOf yen.types.str) allPacks;
      exclude = yen.types.opt (yen.types.listOf yen.types.str) [ ];
    };
    agent-ext =
      { settings, ... }:
      skillsBattery.select {
        root = ../../skills;
        inherit (settings) packs exclude;
      };
  };
}
