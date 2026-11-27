# Yen kit: `ai-harness-antigravity` — mirrors the user's `agent-ext` pool into ~/.gemini/ & Antigravity CLI.
{ yen, types, ... }:
let
  agyBattery = import ../batteries/antigravity.nix;
in
{
  yen.kits.ai-harness-antigravity.roles.user = {
    settings.enable = types.opt types.bool true;
    homeManager =
      { settings, sinks, ... }:
      if settings.enable then
        agyBattery.renderAntigravity {
          from = yen.kinds.user.sinks.agent-ext;
        } { inherit sinks; }
      else
        { };
  };
}
