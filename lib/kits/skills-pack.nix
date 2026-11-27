# Yen kit: `ai-skills` — composable skill pack selection emitted to the user's `agent-ext` sink.
# Roles: `user` (interface: `packs` list of pack names, `exclude` list of skill names).
{ yen, ... }:
let
  inherit (yen.lib)
    all
    same
    listOf
    str
    ;
  skillsBattery = import ../batteries/skills.nix;
  kit = yen.kit.ai-skills;
  isUser = all [
    yen.kinds.member
    (s: same (s.kit or null) kit && s.role == "user")
  ];
  allPacks = [
    "core"
    "orchestration"
    "craft"
    "writing"
    "discovery"
  ];
in
{
  yen.kit.ai-skills = {
    roles.user.interface = {
      packs = {
        type = listOf str;
        default = allPacks;
      };
      exclude = {
        type = listOf str;
        default = [ ];
      };
    };
  };

  yen.kit.ai-skills.aspects.user = {
    at = isUser;
    agent-ext =
      { member, ... }:
      skillsBattery.select {
        root = ../../skills;
        inherit (member.settings) packs exclude;
      };
  };
}
