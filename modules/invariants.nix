# Pure-Nix Yen Datalog invariants over user assemblies and kit roles (zero `_member` scopes, zero string tags!).
{ yen, ... }:
let
  inherit (yen.facts)
    user
    has
    ;
in
{
  imports = [
    ../lib/kits/skills-pack.nix
    ../lib/kits/harness-claude.nix
    ../lib/kits/harness-antigravity.nix
  ];

  # A minimal-profile user must never receive the Antigravity mirror harness.
  yen.invariants.minimal-user-no-antigravity =
    { U }:
    {
      message = "minimal-profile user cannot receive the Antigravity mirror harness (`ai-harness-antigravity`)";
      bad = U;
      pos = [
        (user.profile U yen.profile.minimal)
        (has yen.kits.ai-harness-antigravity.roles.user U)
      ];
    };

  # Any user receiving `ai-skills` must also have a harness (`ai-harness-claude` or `ai-harness-antigravity`).
  yen.invariants.skills-require-harness =
    { U }:
    {
      message = "user with `ai-skills` must also have a harness (`ai-harness-claude` or `ai-harness-antigravity`)";
      bad = U;
      pos = [
        (has yen.kits.ai-skills.roles.user U)
      ];
      neg = [
        (has yen.kits.ai-harness-claude.roles.user U)
        (has yen.kits.ai-harness-antigravity.roles.user U)
      ];
    };
}
