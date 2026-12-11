# Yen kit: `ai-harness-claude` — renders the user's `agent-ext` pool into `programs.claude-code` Home Manager config.
{ yen, ... }:
let
  claudeBattery = import ../batteries/claude.nix;
in
{
  yen.kits.ai-harness-claude = {
    slots = {
      agent-ext =
        if yen.kinds ? user && yen.kinds.user.sinks ? agent-ext then
          yen.types.opt yen.types.sink yen.kinds.user.sinks.agent-ext
        else
          yen.types.sink;
      claude =
        if yen.kinds ? user && yen.kinds.user.sinks ? claude then
          yen.types.opt (yen.types.maybe yen.types.sink) yen.kinds.user.sinks.claude
        else
          yen.types.maybe yen.types.sink;
    };
    roles.user = {
      settings.enable = yen.types.opt yen.types.bool true;
      homeManager =
        {
          settings,
          slots,
          sinks,
          ...
        }:
        claudeBattery.renderAgentExt {
          from = slots.agent-ext;
          claudeSettingsSink = slots.claude;
          enableClaude = settings.enable;
        } { inherit sinks; };
    };
  };
}
