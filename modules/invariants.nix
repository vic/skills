# Lean-4-certifiable Yen Datalog invariants over user assemblies and kit memberships.
{ yen, ... }:
let
  inherit (yen.facts)
    user
    parent
    has
    lt
    ;
in
{
  # A minimal-profile user must never receive the Antigravity mirror harness.
  yen.invariants.minimal-user-no-antigravity =
    { M, U }:
    {
      bad = U;
      pos = [
        (parent M U)
        (user.profile U "minimal")
        (has yen.kit.ai-harness-antigravity.aspects.user M)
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
        (has yen.kit.ai-skills.aspects.user A)
        (has yen.kit.ai-skills.aspects.user B)
        (lt A B)
      ];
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
        (has yen.kit.ai-harness-claude.aspects.user A)
        (has yen.kit.ai-harness-claude.aspects.user B)
        (lt A B)
      ];
    };
}
