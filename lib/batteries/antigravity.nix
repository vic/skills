# Pure-Nix Yen battery for Antigravity / Gemini CLI adapter.
# Normalizes agent YAML frontmatter (strips model/effort, converts CSV tools/skills to YAML lists)
# and projects `agent-ext` skills, agents, and rules into `~/.gemini/`.
let
  b = builtins;

  normalizeLine =
    line:
    if b.match "^(model|effort):.*" line != null then
      null
    else if b.match "^tools: [^\\[].*" line != null then
      "tools: [" + (b.substring 7 (b.stringLength line - 7) line) + "]"
    else if b.match "^skills: [^\\[].*" line != null then
      "skills: [" + (b.substring 8 (b.stringLength line - 8) line) + "]"
    else
      line;

  toAgyAgent =
    text:
    b.concatStringsSep "\n" (
      b.filter (x: x != null) (map normalizeLine (b.filter b.isString (b.split "\n" text)))
    );

  flattenRecords = xs: b.concatLists (map (e: if b.isList e then e else [ e ]) xs);

  byType = t: records: b.filter (r: (r.type or null) == t) records;

  renderRecords = records: {
    home.file =
      (b.listToAttrs (
        map (s: {
          name = ".gemini/skills/${s.name}";
          value = {
            source = s.path;
          };
        }) (byType "skill" records)
      ))
      // (b.listToAttrs (
        map (a: {
          name = ".gemini/agents/${a.name}.md";
          value = {
            text = toAgyAgent a.text;
          };
        }) (byType "agent" records)
      ))
      // (b.listToAttrs (
        map (r: {
          name = ".gemini/rules/${r.name}.md";
          value = {
            inherit (r) text;
          };
        }) (byType "rule" records)
      ));
  };

  sinkName = ref: if b.isAttrs ref.__sink then ref.__sink.name else ref.__sink;

  renderAntigravity =
    { from }:
    { sinks, ... }:
    renderRecords (flattenRecords sinks.${sinkName from});
in
{
  inherit toAgyAgent renderAntigravity;
}
