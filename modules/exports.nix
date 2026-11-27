# Top-level flake exports: reusable `lib` (batteries, kits, catalog, llmAgents), `skills`, `agents`,
# `hooks`, `rules`, `homeModules`, `packages`, `checks`, and pure-Nix `tests`.
{
  yen,
  lib,
  inputs,
  ...
}:
let
  skillsLib = import ../lib;
  testsSuite = import ../tests.nix { inherit inputs lib; };
  srcRoot = ./..;
  systems = [
    "x86_64-linux"
    "aarch64-linux"
    "aarch64-darwin"
  ];
  perSystem =
    f:
    lib.listToAttrs (
      map (s: {
        name = s;
        value = f s inputs.nixpkgs.legacyPackages.${s};
      }) systems
    );
  mkVerifyPkg =
    pkgs:
    pkgs.writeShellApplication {
      name = "skills-verify";
      runtimeInputs = [
        pkgs.coreutils
        pkgs.findutils
        pkgs.gawk
        pkgs.gnugrep
      ];
      text = ''
        exec ${srcRoot}/scripts/verify-repo.sh "''${1:-${srcRoot}}"
      '';
    };
  mkVerifyCheck =
    pkgs:
    pkgs.runCommandLocal "skills-verify-check"
      {
        nativeBuildInputs = [
          pkgs.coreutils
          pkgs.findutils
          pkgs.gawk
          pkgs.gnugrep
        ];
      }
      ''
        sh ${srcRoot}/scripts/verify-repo.sh ${srcRoot}
        touch $out
      '';
  mkUnitTestsCheck =
    pkgs:
    pkgs.runCommandLocal "skills-unit-tests-check" { } ''
      printf '%s\n' ${lib.escapeShellArg (builtins.toJSON testsSuite.summary)}
      ${if testsSuite.summary.ok then "touch $out" else "exit 1"}
    '';
in
{
  yen.aspects.exports = {
    at = yen.kinds.fleet;
    out = {
      lib = skillsLib // {
        llmAgents = inputs.llm-agents.packages;
      };
      inherit (skillsLib.catalog)
        skillPacks
        skills
        agents
        hooks
        rules
        ;
      inherit (skillsLib) homeModules;
      packages = perSystem (
        _: pkgs: {
          ai-tools = skillsLib.catalog.mkAiToolsPkg pkgs;
          skills-verify = mkVerifyPkg pkgs;
        }
      );
      checks = perSystem (
        _: pkgs: {
          skills-verify = mkVerifyCheck pkgs;
          unit-tests = mkUnitTestsCheck pkgs;
        }
      );
      tests = testsSuite;
    };
  };
}
