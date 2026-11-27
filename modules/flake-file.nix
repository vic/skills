# Declares the flake's minimal inputs and metadata for github:denful/flake-file generation.
{ yen, ... }:
{
  yen.aspects.flake-file-inputs = {
    at = yen.root;
    flake-file = {
      description = "Reusable, verified agentic engineering skills, tiered agents, guardrail hooks, and Yen kits";
      outputs = ''
        inputs:
        inputs.yen.mkFlake {
          inherit inputs;
          inherit (inputs.nixpkgs) lib;
        } ./modules
      '';
      inputs = {
        flake-file.url = "github:denful/flake-file";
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
