# Yen kit: `ai-skills` — composable skill pack selection emitted to the user's `agent-ext` sink.
{ types, ... }:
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
      packs = types.opt (types.listOf types.str) allPacks;
      exclude = types.opt (types.listOf types.str) [ ];
    };
    agent-ext =
      { settings, ... }:
      skillsBattery.select {
        root = ../../skills;
        inherit (settings) packs exclude;
      };
  };
}
