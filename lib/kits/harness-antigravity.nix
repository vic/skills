# Yen kit: `ai-harness-antigravity` — mirrors the user's `agent-ext` pool into ~/.gemini/ & Antigravity CLI.
{ yen, ... }:
let
  inherit (yen.lib) all same bool;
  agyBattery = import ../batteries/antigravity.nix;
  kit = yen.kit.ai-harness-antigravity;
  isUser = all [
    yen.kinds.member
    (s: same (s.kit or null) kit && s.role == "user")
  ];
in
{
  yen.kit.ai-harness-antigravity = {
    roles.user.interface = {
      enable = {
        type = bool;
        default = true;
      };
    };
  };

  yen.kit.ai-harness-antigravity.aspects.user = {
    at = isUser;
    homeManager =
      {
        member,
        sinks,
        ...
      }:
      if member.settings.enable then
        agyBattery.renderAntigravity {
          from = yen.kinds.user.sinks.agent-ext;
        } { inherit sinks; }
      else
        { };
  };
}
