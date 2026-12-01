# Reference Yen assembly proving `ai-full-stack` bundle composition via native `parts`,
# ranked Claude settings layering (`yen.reduce.layers`), and dual Claude + Antigravity projection.
{ yen, ... }:
{
  imports = [ ../lib/kits/full-stack.nix ];

  yen.user.reference = {
    profile = yen.profile.full;
  };

  yen.assemblies.reference-stack = yen.kits.ai-full-stack {
    user = {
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
