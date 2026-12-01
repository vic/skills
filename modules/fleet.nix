# Root fleet topology for the `skills` flake: ref-typed profile kind, user sinks, and flake-file wiring.
{
  yen,
  lib,
  inputs,
  ...
}:
let
  systems = [
    "x86_64-linux"
    "aarch64-linux"
    "aarch64-darwin"
  ];
  evalFlakeFile =
    flake-file:
    lib.evalModules {
      specialArgs = { inherit inputs; };
      modules = [
        inputs.flake-file.flakeModules.flake
        { inherit flake-file; }
      ];
    };
  flakeFileForSystem =
    e: system:
    (pkgs: {
      packages.${system}.write-flake = e.config.flake-file.apps.write-flake pkgs;
      checks.${system}.flake-file = e.config.flake-file.check-flake-file pkgs;
    })
      inputs.nixpkgs.legacyPackages.${system};
  flakeFileOut =
    { flake-file, ... }:
    (e: lib.foldl' lib.recursiveUpdate { } (map (flakeFileForSystem e) systems)) (
      evalFlakeFile flake-file
    );
in
{
  # Ref-typed user profile kind (never strings!)
  yen.kinds.profile = { };
  yen.profile.minimal = { };
  yen.profile.standard = { };
  yen.profile.full = { };

  yen.kinds.root = {
    spawns.user = _: yen.user;
    sinks.flake-file = {
      reduce = yen.reduce.merge;
      into.out = flakeFileOut;
    };
  };

  yen.kinds.user = {
    fields.profile = yen.types.opt yen.kinds.profile yen.profile.standard;
    sinks = {
      agent-ext.reduce = yen.reduce.list;
      claude.reduce = yen.reduce.layers;
      homeManager = {
        reduce = yen.reduce.merge;
        into.out =
          { user, homeManager, ... }:
          {
            exampleHomeConfigs.${user.name} = homeManager;
          };
      };
    };
  };
}
