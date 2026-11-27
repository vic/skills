# Reference Yen assembly proving `ai-full-stack` bundle composition, typed interfaces,
# ranked Claude settings layering, and dual Claude + Antigravity harness projection.
{ yen, ... }:
{
  imports = [ ../lib/kits/full-stack.nix ];

  yen.user.reference = {
    profile = "full";
  };

  yen.assembly.reference-stack = {
    kit = yen.kit.ai-full-stack;
    roles.user = {
      at = yen.user.reference;
      settings = {
        prefix = "ai-";
        metaDir = ".ai";
        contextWindow = 200000;
        enableClaude = true;
        enableAntigravity = true;
      };
    };
  };

  yen.aspects.reference-claude-defaults = {
    at = yen.user.reference;
    claude = {
      rank = 10;
      set = {
        permissions.defaultMode = "acceptEdits";
      };
    };
  };
}
