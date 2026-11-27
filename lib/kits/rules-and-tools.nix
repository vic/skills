# Yen kit: `ai-rules-tools` — reusable rules, memory templates (CLAUDE.md / RTK.md), and CLI utilities.
{ yen, ... }:
let
  b = builtins;
  inherit (yen.lib) all same bool;
  kit = yen.kit.ai-rules-tools;
  isUser = all [
    yen.kinds.member
    (s: same (s.kit or null) kit && s.role == "user")
  ];
  optList = cond: val: if cond then [ val ] else [ ];
  ruleRec = name: {
    type = "rule";
    inherit name;
    text = b.readFile (../../rules + "/${name}.md");
  };
  mkRecords =
    s:
    optList s.enableProcessSafety (ruleRec "process-safety")
    ++ optList s.enableNixEval (ruleRec "nix-eval")
    ++ optList s.enableCoreSkillsRule (ruleRec "core-skills")
    ++ optList s.installMemoryTemplates {
      type = "context";
      path = ../../memory/CLAUDE.md;
    }
    ++ optList s.installMemoryTemplates {
      type = "homeFiles";
      files = {
        ".claude/RTK.md".source = ../../memory/RTK.md;
      };
    };
in
{
  yen.kit.ai-rules-tools = {
    roles.user.interface = {
      enableProcessSafety = {
        type = bool;
        default = true;
      };
      enableNixEval = {
        type = bool;
        default = true;
      };
      enableCoreSkillsRule = {
        type = bool;
        default = true;
      };
      installMemoryTemplates = {
        type = bool;
        default = true;
      };
    };
  };

  yen.kit.ai-rules-tools.aspects.user = {
    at = isUser;
    agent-ext = { member, ... }: mkRecords member.settings;
  };
}
