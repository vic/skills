# Root fleet topology for the `skills` flake: kinds, sinks, kit contract, and flake-file wiring.
{
  yen,
  lib,
  inputs,
  ...
}:
let
  kits = yen.lib.batteries.kits;
  claudeBattery = import ../lib/batteries/claude.nix;
  inherit (yen.lib) opt holds attrs;
  assemblies = kits.assemblies (lib.attrValues yen.assembly);
  assemblyTree.instances = yen.kinds.assembly;
  userTree.instances = yen.kinds.user;
  systems = [
    "x86_64-linux"
    "aarch64-linux"
    "aarch64-darwin"
  ];
  flakeFileForSystem =
    flake-file: system:
    yen.lib.batteries.flake-file.write {
      from = yen.kinds.fleet.sinks.flake-file;
      inherit lib inputs;
      pkgs = inputs.nixpkgs.legacyPackages.${system};
    } { sinks.${yen.kinds.fleet.sinks.flake-file.__sink} = flake-file; };
  flakeFileOut =
    { flake-file, ... }:
    lib.foldl' lib.recursiveUpdate { } (map (flakeFileForSystem flake-file) systems);
in
{
  yen.kinds.fleet = {
    spawns.user = _: yen.user;
    sinks = {
      out.reduce = yen.lib.reduce.merge;
      exports.reduce = kits.exports { isMember = holds yen.kinds.member; };
      flake-file = {
        reduce = yen.lib.reduce.merge;
        out = flakeFileOut;
      };
    };
  };

  yen.kinds.user = {
    fields.profile = opt yen.lib.str "standard";
    spawns.member = kits.members { inherit assemblies holds; };
    sinks = {
      agent-ext.reduce = yen.lib.reduce.list;
      claude.reduce = claudeBattery.layersReducer;
      homeManager = {
        reduce = yen.lib.reduce.merge;
        out =
          { user, homeManager, ... }:
          {
            exampleHomeConfigs.${user.name} = homeManager;
          };
      };
    };
  };

  yen.kinds.member = { };

  yen.kinds.kit.fields = {
    roles = opt attrs { };
    constraints = opt attrs { };
    exports = opt (yen.lib.listOf yen.lib.str) [ ];
    adds = opt (yen.lib.is lib.isFunction) (_: { });
  };

  yen.kinds.assembly.fields = {
    kit = yen.kinds.kit;
    roles = opt attrs { };
  };

  yen.aspects.contract = {
    at = yen.kinds.fleet;
    cycle =
      { tree, ... }:
      {
        tree = [
          assemblyTree
          userTree
        ];
        errors = [
          (kits.contract {
            assemblies = kits.assemblies (tree.select assemblyTree);
            machines = tree.select userTree;
            inherit holds;
          })
        ];
      };
  };

  yen.aspects.settings-typed = {
    at = yen.kinds.member;
    errors = kits.settings-typed;
  };

  yen.fleet.main = { };
  yen.flake = { out, ... }: out;
}
