# Yen kit: `ai-harness-claude` — renders the user's `agent-ext` pool into `programs.claude-code` Home Manager config.
{ yen, types, ... }:
let
  claudeBattery = import ../batteries/claude.nix;
in
{
  yen.kits.ai-harness-claude.roles.user = {
    settings.enable = types.opt types.bool true;
    homeManager =
      { settings, sinks, ... }:
      claudeBattery.renderAgentExt {
        from = yen.kinds.user.sinks.agent-ext;
        claudeSettingsSink = yen.kinds.user.sinks.claude;
        enableClaude = settings.enable;
      } { inherit sinks; };
  };
}
