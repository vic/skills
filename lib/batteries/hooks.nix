# Pure-Nix Yen battery for parameterized deterministic Claude Code hooks.
# Wraps each POSIX sh hook with environment variables from kit/user settings (zero hardcoded paths).
let
  b = builtins;

  envPrefix =
    envAttrs:
    b.concatStringsSep " " (
      map (k: "${k}=${b.toJSON (toString envAttrs.${k})}") (b.attrNames envAttrs)
    );

  mkCmd =
    envAttrs: scriptPath:
    (pfx: if pfx == "" then "${scriptPath}" else "env ${pfx} ${scriptPath}") (envPrefix envAttrs);

  mkEntry =
    matcher: cmd:
    (if matcher == null then { } else { inherit matcher; })
    // {
      hooks = [
        {
          type = "command";
          command = cmd;
        }
      ];
    };

  optList = cond: val: if cond then [ val ] else [ ];

  optEvent = name: list: if list == [ ] then { } else { ${name} = list; };

  buildHooks =
    {
      hooksDir ? ../../hooks,
      metaDir ? ".ai",
      contextWindow ? 200000,
      handoffPct ? 70,
      compactPct ? 90,
      stubMaxSec ? 1800,
      exemptAgentPrefixes ? "ai-,vic-",
      evidenceRegex ? ".+",
      skillsSourceNote ? "",
      enableTierGate ? true,
      enableAgentGuard ? true,
      enableEvidenceGate ? true,
      enableDevPrinciple ? true,
      enableStopGate ? true,
      enablePreCompact ? true,
      enableSubagentBrief ? true,
      enableDirenv ? true,
      enableBudget ? false,
    }:
    (optEvent "PreToolUse" (
      optList enableTierGate (
        mkEntry "Agent" (
          mkCmd { AI_EXEMPT_AGENT_PREFIXES = exemptAgentPrefixes; } (hooksDir + "/agent-tier-gate.sh")
        )
      )
      ++ optList enableAgentGuard (mkEntry "Bash" (mkCmd { } (hooksDir + "/agent-guard.sh")))
      ++ optList enableEvidenceGate (
        mkEntry "Edit|Write|MultiEdit|NotebookEdit|Bash" (
          mkCmd {
            AI_META_DIR = metaDir;
            AI_STUB_MAX_SEC = stubMaxSec;
            AI_EVIDENCE_REGEX = evidenceRegex;
          } (hooksDir + "/evidence-gate.sh")
        )
      )
      ++ optList enableDevPrinciple (
        mkEntry "Edit|Write|MultiEdit|NotebookEdit" (mkCmd { } (hooksDir + "/dev-principle.sh"))
      )
    ))
    // (optEvent "PostToolUse" (
      optList enableBudget (
        mkEntry null (mkCmd { AI_CONTEXT_WINDOW = contextWindow; } (hooksDir + "/budget.sh"))
      )
    ))
    // (optEvent "Stop" (
      optList enableStopGate (
        mkEntry null (
          mkCmd {
            AI_META_DIR = metaDir;
            AI_CONTEXT_WINDOW = contextWindow;
            AI_HANDOFF_PCT = handoffPct;
          } (hooksDir + "/stop-gate.sh")
        )
      )
    ))
    // (optEvent "PreCompact" (
      optList enablePreCompact (
        mkEntry null (
          mkCmd {
            AI_CONTEXT_WINDOW = contextWindow;
            AI_COMPACT_PCT = compactPct;
          } (hooksDir + "/pre-compact.sh")
        )
      )
    ))
    // (optEvent "SubagentStart" (
      optList enableSubagentBrief (
        mkEntry null (
          mkCmd (if skillsSourceNote == "" then { } else { AI_SKILLS_SOURCE_NOTE = skillsSourceNote; }) (
            hooksDir + "/subagent-brief.sh"
          )
        )
      )
    ))
    // (optEvent "SessionStart" (
      optList enableDirenv (mkEntry null (mkCmd { } (hooksDir + "/load-direnv.sh")))
    ));
in
{
  inherit buildHooks;

  # Battery: produce a `{ type = "hooks"; hooks = ...; }` record for `agent-ext`
  record = cfg: {
    type = "hooks";
    hooks = buildHooks cfg;
  };
}
