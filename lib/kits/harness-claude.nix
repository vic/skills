# Yen kit: `ai-harness-claude` — renders the user's `agent-ext` pool into `programs.claude-code` Home Manager config.
{ yen, ... }:
let
  inherit (yen.lib) all same bool;
  claudeBattery = import ../batteries/claude.nix;
  kit = yen.kit.ai-harness-claude;
  isUser = all [
    yen.kinds.member
    (s: same (s.kit or null) kit && s.role == "user")
  ];
in
{
  yen.kit.ai-harness-claude = {
    roles.user.interface = {
      enable = {
        type = bool;
        default = true;
      };
    };
  };

  yen.kit.ai-harness-claude.aspects.user = {
    at = isUser;
    homeManager =
      {
        member,
        sinks,
        ...
      }:
      claudeBattery.renderAgentExt {
        from = yen.kinds.user.sinks.agent-ext;
        claudeSettingsSink = yen.kinds.user.sinks.claude;
        enableClaude = member.settings.enable;
      } { inherit sinks; };
  };
}
