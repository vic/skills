# Public pure-Nix entry point for `skills` batteries, kits, catalog, and Home Manager modules.
let
  b = builtins;

  skillsBattery = import ./batteries/skills.nix;
  agentsBattery = import ./batteries/agents.nix;
  hooksBattery = import ./batteries/hooks.nix;
  claudeBattery = import ./batteries/claude.nix;
  antigravityBattery = import ./batteries/antigravity.nix;

  skillsRoot = ../skills;
  agentsRoot = ../agents;
  hooksRoot = ../hooks;
  rulesRoot = ../rules;
  binRoot = ../bin;
  memoryRoot = ../memory;

  defaultRules = [
    "process-safety"
    "nix-eval"
    "core-skills"
  ];

  readRules =
    names:
    b.listToAttrs (
      map (n: {
        name = n;
        value = b.readFile (rulesRoot + "/${n}.md");
      }) names
    );

  mkAiToolsPkg =
    pkgs:
    pkgs.runCommandLocal "ai-skills-tools" { } ''
      mkdir -p $out/bin
      for f in ${binRoot}/*; do
        install -Dm755 "$f" "$out/bin/$(basename "$f")"
      done
    '';

  mkAgyFiles =
    skillRecs: agentRecs:
    (b.listToAttrs (
      map (s: {
        name = ".gemini/skills/${s.name}";
        value = {
          source = s.path;
        };
      }) skillRecs
    ))
    // (b.listToAttrs (
      map (a: {
        name = ".gemini/agents/${a.name}.md";
        value = {
          text = antigravityBattery.toAgyAgent a.text;
        };
      }) agentRecs
    ));

  renderHomeModule =
    {
      enableClaude,
      enableAntigravity,
      enableHooks,
      installMemory,
      installCliTools,
      metaDir,
      contextWindow,
      skillRecs,
      agentRecs,
      pkgs,
    }:
    {
      programs.claude-code =
        {
          enable = enableClaude;
          skills = skillsBattery.toByName skillRecs;
          agents = agentsBattery.toByName agentRecs;
          rules = readRules defaultRules;
          settings =
            if enableHooks then
              {
                hooks = hooksBattery.buildHooks {
                  hooksDir = hooksRoot;
                  inherit metaDir contextWindow;
                };
              }
            else
              { };
        }
        // (if installMemory then { context = memoryRoot + "/CLAUDE.md"; } else { });
      home.file =
        (if installMemory then { ".claude/RTK.md".source = memoryRoot + "/RTK.md"; } else { })
        // (if enableAntigravity then mkAgyFiles skillRecs agentRecs else { });
      home.packages = if installCliTools then [ (mkAiToolsPkg pkgs) ] else [ ];
    };

  mkHomeModule =
    {
      packs ? null,
      excludeSkills ? [ ],
      agentTiers ? agentsBattery.allTiers,
      agentPrefix ? "ai-",
      extraAgentTools ? [ ],
      extraAgentSkills ? [ ],
      metaDir ? ".ai",
      contextWindow ? 200000,
      enableHooks ? true,
      enableClaude ? true,
      enableAntigravity ? false,
      installMemory ? true,
      installCliTools ? true,
    }:
    { pkgs, ... }:
    renderHomeModule {
      inherit
        enableClaude
        enableAntigravity
        enableHooks
        installMemory
        installCliTools
        metaDir
        contextWindow
        pkgs
        ;
      skillRecs = skillsBattery.select {
        root = skillsRoot;
        inherit packs;
        exclude = excludeSkills;
      };
      agentRecs = agentsBattery.select {
        root = agentsRoot;
        tiers = agentTiers;
        prefix = agentPrefix;
        extraTools = extraAgentTools;
        extraSkills = extraAgentSkills;
      };
    };
in
{
  batteries = {
    skills = skillsBattery;
    agents = agentsBattery;
    hooks = hooksBattery;
    claude = claudeBattery;
    antigravity = antigravityBattery;
  };

  kits = {
    skills-pack = import ./kits/skills-pack.nix;
    agents-roster = import ./kits/agents-roster.nix;
    guardrail-hooks = import ./kits/guardrail-hooks.nix;
    rules-and-tools = import ./kits/rules-and-tools.nix;
    harness-claude = import ./kits/harness-claude.nix;
    harness-antigravity = import ./kits/harness-antigravity.nix;
    full-stack = import ./kits/full-stack.nix;
  };

  catalog = {
    skillPacks = skillsBattery.packCatalog skillsRoot;
    skills = skillsBattery.toByName (skillsBattery.select { root = skillsRoot; });
    agents = agentsBattery.toByName (agentsBattery.select { root = agentsRoot; });
    hooks = hooksRoot;
    rules = readRules defaultRules;
    inherit mkAiToolsPkg;
  };

  homeModules = {
    default = mkHomeModule { };
    claude = mkHomeModule {
      enableClaude = true;
      enableAntigravity = false;
    };
    antigravity = mkHomeModule {
      enableClaude = false;
      enableAntigravity = true;
    };
    skillsOnly = mkHomeModule {
      enableHooks = false;
      installMemory = false;
      installCliTools = false;
      agentTiers = [ ];
    };
    inherit mkHomeModule;
  };
}
