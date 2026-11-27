# Yen bundle kit: `ai-full-stack` — composes skills, tiered agents, guardrail hooks, rules,
# Claude Code harness, and Antigravity harness into ONE reusable assembly via `adds`.
{ yen, lib, ... }:
let
  inherit (yen.lib)
    listOf
    str
    int
    bool
    ;
  settingsOf = r: m: if lib.isFunction (r.settings or { }) then r.settings m else r.settings or { };
  pick =
    names: a: m:
    lib.intersectAttrs (lib.genAttrs names (_: null)) (settingsOf a.roles.user m);
  rename =
    srcKey: dstKey: a: m:
    if (settingsOf a.roles.user m) ? ${srcKey} then
      { ${dstKey} = (settingsOf a.roles.user m).${srcKey}; }
    else
      { };
  allPacks = [
    "core"
    "orchestration"
    "craft"
    "writing"
    "discovery"
  ];
  allTiers = [
    "low"
    "medium"
    "high"
    "xhigh"
  ];
in
{
  imports = [
    ./skills-pack.nix
    ./agents-roster.nix
    ./guardrail-hooks.nix
    ./rules-and-tools.nix
    ./harness-claude.nix
    ./harness-antigravity.nix
  ];

  yen.kit.ai-full-stack = {
    roles.user.interface = {
      packs = {
        type = listOf str;
        default = allPacks;
      };
      exclude = {
        type = listOf str;
        default = [ ];
      };
      tiers = {
        type = listOf str;
        default = allTiers;
      };
      prefix = {
        type = str;
        default = "ai-";
      };
      extraTools = {
        type = listOf str;
        default = [ ];
      };
      extraSkills = {
        type = listOf str;
        default = [ ];
      };
      metaDir = {
        type = str;
        default = ".ai";
      };
      contextWindow = {
        type = int;
        default = 200000;
      };
      enableEvidenceGate = {
        type = bool;
        default = true;
      };
      enableClaude = {
        type = bool;
        default = true;
      };
      enableAntigravity = {
        type = bool;
        default = true;
      };
    };

    adds = a: {
      skills = {
        kit = yen.kit.ai-skills;
        roles.user = {
          inherit (a.roles.user) at;
          settings = pick [ "packs" "exclude" ] a;
        };
      };
      agents = {
        kit = yen.kit.ai-agents;
        roles.user = {
          inherit (a.roles.user) at;
          settings = pick [ "tiers" "prefix" "extraTools" "extraSkills" ] a;
        };
      };
      hooks = {
        kit = yen.kit.ai-hooks;
        roles.user = {
          inherit (a.roles.user) at;
          settings = pick [ "metaDir" "contextWindow" "enableEvidenceGate" ] a;
        };
      };
      rules-tools = {
        kit = yen.kit.ai-rules-tools;
        roles.user.at = a.roles.user.at;
      };
      claude = {
        kit = yen.kit.ai-harness-claude;
        roles.user = {
          inherit (a.roles.user) at;
          settings = rename "enableClaude" "enable" a;
        };
      };
      antigravity = {
        kit = yen.kit.ai-harness-antigravity;
        roles.user = {
          inherit (a.roles.user) at;
          settings = rename "enableAntigravity" "enable" a;
        };
      };
    };
  };
}
