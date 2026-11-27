# Pure-Nix Yen Datalog invariants over user assemblies and kit memberships (zero string tags!).
{ yen, ... }:
let
  inherit (yen.facts)
    user
    parent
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
    { M, U }:
    {
      bad = U;
      pos = [
        (parent M U)
        (user.profile U yen.profile.minimal)
        (has yen.kits.ai-harness-antigravity.roles.user M)
      ];
    };

  # No user receives duplicate `ai-skills` kit memberships (prevents conflicting pack sets).
  yen.invariants.unique-skills-membership =
    {
      A,
      B,
      U,
    }:
    {
      bad = [
        A
        B
      ];
      pos = [
        (parent A U)
        (parent B U)
        (has yen.kits.ai-skills.roles.user A)
        (has yen.kits.ai-skills.roles.user B)
      ];
      when = [ (A.lt B) ];
    };

  # No user receives duplicate Claude Code harness renderers.
  yen.invariants.unique-claude-harness =
    {
      A,
      B,
      U,
    }:
    {
      bad = [
        A
        B
      ];
      pos = [
        (parent A U)
        (parent B U)
        (has yen.kits.ai-harness-claude.roles.user A)
        (has yen.kits.ai-harness-claude.roles.user B)
      ];
      when = [ (A.lt B) ];
    };
}
