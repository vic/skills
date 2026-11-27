# Pure-Nix Yen battery for Claude Code: ranked settings reducer + unified `agent-ext` renderer.
let
  b = builtins;

  mergeHooks =
    a: c:
    b.listToAttrs (
      map (k: {
        name = k;
        value = (a.${k} or [ ]) ++ (c.${k} or [ ]);
      }) (b.attrNames (a // c))
    );

  deepMerge =
    a: c:
    b.listToAttrs (
      map (k: {
        name = k;
        value =
          if (a ? ${k}) && (c ? ${k}) && b.isAttrs a.${k} && b.isAttrs c.${k} then
            deepMerge a.${k} c.${k}
          else
            c.${k} or a.${k};
      }) (b.attrNames (a // c))
    );

  # Reducer for a ranked `claude` settings sink: each element is `{ rank ? 0; set; }`
  layersReducer = elements: {
    value = b.foldl' (acc: e: deepMerge acc (e.value.set or { })) { } (
      b.sort (x: y: (x.value.rank or 0) < (y.value.rank or 0)) elements
    );
    errors = [ ];
  };

  flattenRecords = xs: b.concatLists (map (e: if b.isList e then e else [ e ]) xs);

  byType = t: records: b.filter (r: (r.type or null) == t) records;

  renderRecords =
    {
      extraSettings,
      claudePackage,
      enableClaude,
    }:
    records:
    (hooks: contexts: {
      programs.claude-code = {
        enable = enableClaude;
        skills = b.listToAttrs (
          map (s: {
            inherit (s) name;
            value = s.path;
          }) (byType "skill" records)
        );
        agents = b.listToAttrs (
          map (a: {
            inherit (a) name;
            value = a.text;
          }) (byType "agent" records)
        );
        rules = b.listToAttrs (
          map (r: {
            inherit (r) name;
            value = r.text;
          }) (byType "rule" records)
        );
        settings = deepMerge extraSettings (if hooks == { } then { } else { inherit hooks; });
      }
      // (if claudePackage == null then { } else { package = claudePackage; })
      // (if contexts == [ ] then { } else { context = (b.head contexts).path; });
      home.file = b.foldl' (acc: f: acc // f.files) { } (byType "homeFiles" records);
      home.packages = b.concatLists (map (p: p.packages) (byType "packages" records));
    })
      (b.foldl' (acc: h: mergeHooks acc h.hooks) { } (byType "hooks" records))
      (byType "context" records);

  sinkName = ref: if b.isAttrs ref.__sink then ref.__sink.name else ref.__sink;

  renderAgentExt =
    {
      from,
      claudeSettingsSink ? null,
      claudePackage ? null,
      enableClaude ? true,
    }:
    { sinks, ... }:
    renderRecords {
      extraSettings = if claudeSettingsSink == null then { } else sinks.${sinkName claudeSettingsSink};
      inherit claudePackage enableClaude;
    } (flattenRecords sinks.${sinkName from});
in
{
  inherit
    mergeHooks
    deepMerge
    layersReducer
    flattenRecords
    renderAgentExt
    ;
}
