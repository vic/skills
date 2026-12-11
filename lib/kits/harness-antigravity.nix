# Yen kit: `ai-harness-antigravity` — mirrors the user's `agent-ext` pool into ~/.gemini/ & Antigravity CLI.
{ yen, ... }:
let
  agyBattery = import ../batteries/antigravity.nix;
in
{
  yen.kits.ai-harness-antigravity = {
    slots.agent-ext =
      if yen.kinds ? user && yen.kinds.user.sinks ? agent-ext then
        yen.types.opt yen.types.sink yen.kinds.user.sinks.agent-ext
      else
        yen.types.sink;
    roles.user = {
      settings.enable = yen.types.opt yen.types.bool true;
      homeManager =
        {
          settings,
          slots,
          sinks,
          ...
        }:
        if settings.enable then
          agyBattery.renderAntigravity {
            from = slots.agent-ext;
          } { inherit sinks; }
        else
          { };
    };
  };
}
