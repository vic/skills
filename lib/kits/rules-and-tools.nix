# Yen kit: `ai-rules-tools` — reusable rules, memory templates (CLAUDE.md / RTK.md), and CLI utilities.
{ yen, ... }:
let
  b = builtins;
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
  yen.kits.ai-rules-tools = {
    slots.agent-ext =
      if yen.kinds ? user && yen.kinds.user.sinks ? agent-ext then
        yen.types.opt yen.types.sink yen.kinds.user.sinks.agent-ext
      else
        yen.types.sink;
    roles.user = {
      settings = {
        enableProcessSafety = yen.types.opt yen.types.bool true;
        enableNixEval = yen.types.opt yen.types.bool true;
        enableCoreSkillsRule = yen.types.opt yen.types.bool true;
        installMemoryTemplates = yen.types.opt yen.types.bool true;
      };
      emit = { settings, slots, ... }: yen.emit slots.agent-ext (mkRecords settings);
    };
  };
}
