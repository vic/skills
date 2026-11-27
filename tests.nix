# Pure-Nix verification suite for `skills` batteries, kits, adapters, reference assembly, and Datalog invariants.
{
  inputs,
  lib,
}:
let
  b = builtins;
  skillsLib = import ./lib;
  inherit (skillsLib) batteries catalog;

  allSkills = batteries.skills.select { root = ./skills; };
  coreOnly = batteries.skills.select {
    root = ./skills;
    packs = [ "core" ];
    exclude = [ "jj" ];
  };
  allAgents = batteries.agents.select {
    root = ./agents;
    prefix = "ai-";
    extraTools = [
      "Read"
      "mcp__demo__ping"
    ];
    extraSkills = [
      "pie"
      "extra-skill"
    ];
  };
  sampleAgent = b.head (b.filter (a: a.name == "ai-probe") allAgents);
  agySample = batteries.antigravity.toAgyAgent sampleAgent.text;

  hooksCfg = batteries.hooks.buildHooks {
    hooksDir = ./hooks;
    metaDir = ".custom-ai";
    contextWindow = 100000;
    exemptAgentPrefixes = "team-,ai-";
  };

  layered = batteries.claude.layersReducer [
    {
      value = {
        rank = 20;
        set = {
          a = 2;
          nested.x = "override";
        };
      };
    }
    {
      value = {
        rank = 5;
        set = {
          a = 1;
          nested = {
            x = "base";
            y = "kept";
          };
        };
      };
    }
  ];

  # Negative-control Datalog invariant checks via live `inputs.yen.eval`!
  minimalBadFleet = inputs.yen.eval {
    args = { inherit inputs lib; };
    modules = [
      ./modules/fleet.nix
      ./modules/invariants.nix
      ./lib/kits/harness-antigravity.nix
      (
        { yen, ... }:
        {
          yen.user.tiny.profile = yen.profile.minimal;
          yen.assemblies.bad-agy = yen.kits.ai-harness-antigravity {
            user.at = yen.user.tiny;
          };
        }
      )
    ];
  };

  dupSkillsFleet = inputs.yen.eval {
    args = { inherit inputs lib; };
    modules = [
      ./modules/fleet.nix
      ./modules/invariants.nix
      ./lib/kits/skills-pack.nix
      (
        { yen, ... }:
        {
          yen.user.dup = { };
          yen.assemblies.s1 = yen.kits.ai-skills { user.at = yen.user.dup; };
          yen.assemblies.s2 = yen.kits.ai-skills { user.at = yen.user.dup; };
        }
      )
    ];
  };

  # Verify the live Yen evaluation of this flake's own reference assembly!
  selfOut = inputs.self.outputs;
  refHm = selfOut.exampleHomeConfigs.reference;

  assertions = {
    skillCountIs49 = b.length allSkills == 49;
    packCountIs5 = b.length (b.attrNames catalog.skillPacks) == 5;
    excludeWorks = b.length coreOnly == 14 && !(b.any (s: s.name == "jj") coreOnly);
    agentCountIs21 = b.length allAgents == 21;
    agentPrefixApplied =
      sampleAgent.name == "ai-probe" && b.match ".*name: ai-probe.*" sampleAgent.text != null;
    agentDedupeApplied = b.match ".*mcp__demo__ping.*" sampleAgent.text != null;
    agentContractsAppended = b.match ".*Worker Contract.*" sampleAgent.text != null;
    agyStripsModel = b.match ".*model:.*" agySample == null;
    agyStripsEffort = b.match ".*effort:.*" agySample == null;
    agyConvertsToolsList = b.match ".*tools: \\[.*" agySample != null;
    hooksParameterized =
      b.match ".*AI_META_DIR=\"\\.custom-ai\".*" (b.elemAt (b.elemAt hooksCfg.PreToolUse 2).hooks 0)
      .command != null;
    layersReducerRanks =
      layered.value.a == 2 && layered.value.nested.x == "override" && layered.value.nested.y == "kept";
    refAssemblyHasAll49Skills = b.length (b.attrNames refHm.programs.claude-code.skills) == 49;
    refAssemblyHasAll21Agents = b.length (b.attrNames refHm.programs.claude-code.agents) == 21;
    refAssemblyHas3Rules = b.length (b.attrNames refHm.programs.claude-code.rules) == 3;
    refAssemblyHasHooks = refHm.programs.claude-code.settings ? hooks;
    refAssemblyHasClaudeLayer =
      (refHm.programs.claude-code.settings.permissions.defaultMode or null) == "acceptEdits";
    refAssemblyHasAntigravityMirror =
      refHm.home.file ? ".gemini/skills/pie" && refHm.home.file ? ".gemini/agents/ai-probe.md";
    minimalUserNoAntigravityCaught =
      !minimalBadFleet.ok
      && b.any (v: v.invariant == "minimal-user-no-antigravity") minimalBadFleet.check.violations;
    duplicateSkillsMembershipCaught =
      !dupSkillsFleet.ok
      && b.any (v: v.invariant == "unique-skills-membership") dupSkillsFleet.check.violations;
  };

  failed = b.filter (k: !assertions.${k}) (b.attrNames assertions);
in
{
  inherit assertions failed;
  summary = {
    ok = failed == [ ];
    total = b.length (b.attrNames assertions);
    passed = b.length (b.attrNames assertions) - b.length failed;
    inherit failed;
  };
}
