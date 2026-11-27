# Declares the flake's sole inputs and metadata for github:denful/flake-file generation.
{ yen, ... }:
{
  yen.aspects.flake-file-inputs = {
    at = yen.kinds.fleet;
    flake-file = {
      description = "Reusable, verified agentic engineering skills, tiered agents, guardrail hooks, and Yen kits";
      outputs = ''
        inputs:
        inputs.yen.lib.mkFlake {
          inherit inputs;
          inherit (inputs.nixpkgs) lib;
        } (inputs.import-tree ./modules)
      '';
      inputs = {
        flake-file.url = "github:denful/flake-file";
        import-tree.url = "github:denful/import-tree";
        llm-agents = {
          url = "github:numtide/llm-agents.nix";
          inputs.nixpkgs.follows = "nixpkgs";
        };
        nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
        yen.url = "github:vic/yen";
      };
    };
  };
}
