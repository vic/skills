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

  missingHarnessFleet = inputs.yen.eval {
    args = { inherit inputs lib; };
    modules = [
      ./modules/fleet.nix
      ./modules/invariants.nix
      ./lib/kits/skills-pack.nix
      (
        { yen, ... }:
        {
          yen.user.lone = { };
          yen.assemblies.s1 = yen.kits.ai-skills { user.at = yen.user.lone; };
        }
      )
    ];
  };

  fullStackDropFleet = inputs.yen.eval {
    args = { inherit inputs lib; };
    modules = [
      ./modules/fleet.nix
      ./lib/kits/full-stack.nix
      (
        { yen, ... }:
        {
          yen.user.broken = {
            drop = [ yen.kits.ai-skills.roles.user ];
          };
          yen.assemblies.fs = yen.kits.ai-full-stack { user.at = yen.user.broken; };
        }
      )
    ];
  };

  # Custom `.bind` onto a non-`user` kind sink (zero `modules/fleet.nix`, zero `yen.kinds.user`)!
  customBindFleet = inputs.yen.eval {
    args = { inherit inputs lib; };
    modules = [
      ./lib/kits/full-stack.nix
      (
        { yen, ... }:
        {
          yen.kinds.root.spawns.machine = _: yen.machine;
          yen.kinds.machine.sinks = {
            pool.reduce = yen.reduce.list;
            homeManager = {
              reduce = yen.reduce.merge;
              into.out =
                { machine, homeManager, ... }:
                {
                  machines.${machine.name} = homeManager;
                };
            };
          };
          yen.aspects.export-role-refs = {
            at = yen.root;
            out = {
              skillsRoleRef = yen.kits.ai-skills.roles.user;
              fullStackRoleRef = yen.kits.ai-full-stack.roles.user;
            };
          };
          yen.relations.machineHasSkills =
            { M }:
            {
              head = yen.relations.machineHasSkills M;
              pos = [ (yen.facts.has yen.kits.ai-skills.roles.user M) ];
            };
          yen.queries.machineHasSkills = {
            params.M = yen.kinds.machine;
            answer = { M, result, ... }: result.check.why (yen.relations.machineHasSkills M) != [ ];
          };
          yen.machine.devbox = { };
          yen.assemblies.dev-ai =
            yen.kits.ai-full-stack.bind
              {
                agent-ext = yen.kinds.machine.sinks.pool;
              }
              {
                user.at = yen.machine.devbox;
              };
        }
      )
    ];
  };

  # Verify the live Yen evaluation of this flake's own reference assembly!
  selfOut = inputs.self.outputs;
  refHm = selfOut.exampleHomeConfigs.reference;

  assertions = {
    skillCountIs51 = b.length allSkills == 51;
    packCountIs5 = b.length (b.attrNames catalog.skillPacks) == 5;
    excludeWorks = b.length coreOnly == 16 && !(b.any (s: s.name == "jj") coreOnly);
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
    refAssemblyHasAll51Skills = b.length (b.attrNames refHm.programs.claude-code.skills) == 51;
    refAssemblyHasAll21Agents = b.length (b.attrNames refHm.programs.claude-code.agents) == 21;
    refAssemblyHas3Rules = b.length (b.attrNames refHm.programs.claude-code.rules) == 3;
    refAssemblyHasHooks = refHm.programs.claude-code.settings ? hooks;
    refAssemblyHasClaudeLayer =
      (refHm.programs.claude-code.settings.permissions.defaultMode or null) == "acceptEdits";
    refAssemblyHasAntigravityMirror =
      refHm.home.file ? ".gemini/skills/pie"
      && refHm.home.file ? ".gemini/skills/token-cache"
      && refHm.home.file ? ".gemini/agents/ai-probe.md";
    zeroMemberScopes =
      !(b.any (s: s.kind == [ "_member" ] || b.match ".*_member.*" s.id != null) selfOut.yen.scopes)
      && !(b.any (f: b.elem "_member" f) selfOut.yen.facts)
      && !(b.any (
        s: s.kind == [ "_member" ] || b.match ".*_member.*" s.id != null
      ) customBindFleet.scopes)
      && !(b.any (f: b.elem "_member" f) customBindFleet.facts);
    directHasRoleOnUser =
      (selfOut.yen.explain customBindFleet.out.skillsRoleRef "user:reference").active
      && (selfOut.yen.explain customBindFleet.out.fullStackRoleRef "user:reference").active;
    minimalUserNoAntigravityCaught =
      !minimalBadFleet.ok
      && b.any (
        v: v.invariant == "minimal-user-no-antigravity" && b.isString (v.message or null)
      ) minimalBadFleet.check.violations;
    missingHarnessCaught =
      !missingHarnessFleet.ok
      && b.any (
        v: v.invariant == "skills-require-harness" && b.isString (v.message or null)
      ) missingHarnessFleet.check.violations;
    fullStackDropMissingKitCaught =
      !fullStackDropFleet.ok
      && b.any (
        v: v.invariant == "krole:ai-full-stack.user" && b.isString (v.message or null)
      ) fullStackDropFleet.check.violations;
    customBindWorksOnMachineKind =
      customBindFleet.ok
      && b.length (b.attrNames customBindFleet.out.machines.devbox.programs.claude-code.skills) == 51
      && customBindFleet.out.machines.devbox.home.file ? ".gemini/skills/pie"
      && customBindFleet.out.machines.devbox.home.file ? ".gemini/skills/token-cache"
      && (customBindFleet.explain customBindFleet.out.skillsRoleRef "machine:devbox").active
      && customBindFleet.ask.machineHasSkills { M = "devbox"; };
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
