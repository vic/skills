# Pure-Nix Yen battery for discovering, prefixing, enriching, and deduplicating tiered agent definitions.
# Strictly 1 let at top; zero with/rec/throw.
let
  b = builtins;

  allTiers = [
    "low"
    "medium"
    "high"
    "xhigh"
  ];

  trim =
    s:
    (m: if m == null then "" else b.elemAt m 0) (
      b.match "[[:space:]]*(.*[^[:space:]])[[:space:]]*" s
    );

  splitCsv =
    s:
    b.filter (x: x != "") (map trim (b.filter b.isString (b.split "," s)));

  dedupe =
    xs:
    b.foldl' (acc: x: if b.elem x acc then acc else acc ++ [ x ]) [ ] xs;

  joinCsv = xs: b.concatStringsSep ", " xs;

  patchHeaderLine =
    key: extras: line:
    (
      pfx: n:
      if extras == [ ] then
        line
      else if b.substring 0 n line == pfx then
        "${pfx}${joinCsv (dedupe (extras ++ splitCsv (b.substring n (b.stringLength line - n) line)))}"
      else
        line
    ) "${key}: " (b.stringLength "${key}: ");

  renameLine =
    prefix: line:
    if prefix == "" then
      line
    else if b.substring 0 6 line == "name: " then
      "name: ${prefix}${trim (b.substring 6 (b.stringLength line - 6) line)}"
    else
      line;

  transformAgent =
    {
      prefix ? "",
      extraTools ? [ ],
      extraSkills ? [ ],
      contractText ? "",
    }:
    raw:
    (
      body: if contractText == "" then body else "${body}\n\n${contractText}"
    ) (
      b.concatStringsSep "\n" (
        map (
          l:
          patchHeaderLine "skills" extraSkills (
            patchHeaderLine "tools" extraTools (renameLine prefix l)
          )
        ) (b.filter b.isString (b.split "\n" raw))
      )
    );

  loadContracts =
    root: names:
    b.concatStringsSep "\n\n" (
      map (n: b.readFile (root + "/_contracts/${n}.md")) names
    );

  discoverTier =
    root: tier:
    (
      dir:
      (
        entries:
        map (f: {
          type = "agent";
          name = b.substring 0 (b.stringLength f - 3) f;
          inherit tier;
          path = dir + "/${f}";
          raw = b.readFile (dir + "/${f}");
        }) (
          b.filter (
            n: entries.${n} == "regular" && b.match ".*\\.md$" n != null
          ) (b.attrNames entries)
        )
      ) (if b.pathExists dir then b.readDir dir else { })
    ) (root + "/${tier}");

  selectAgents =
    {
      root ? ../../agents,
      tiers ? allTiers,
      prefix ? "",
      extraTools ? [ ],
      extraSkills ? [ ],
      contracts ? [
        "worker-contract"
        "workspace-law"
        "tracker-law"
      ],
    }:
    (
      contractText:
      map (a: {
        type = "agent";
        name = "${prefix}${a.name}";
        tier = a.tier;
        text = transformAgent {
          inherit
            prefix
            extraTools
            extraSkills
            contractText
            ;
        } a.raw;
      }) (b.concatLists (map (discoverTier root) tiers))
    ) (loadContracts root contracts);

  toByName =
    records:
    b.listToAttrs (
      map (r: {
        name = r.name;
        value = r.text;
      }) records
    );

  extractAgents =
    raw: b.filter (e: (e.type or null) == "agent") (b.concatLists (map (e: if b.isList e then e else [ e ]) raw));
in
{
  inherit
    allTiers
    dedupe
    selectAgents
    toByName
    ;

  # Battery: select agents -> list of `{ type = "agent"; name; tier; text; }` records
  select = selectAgents;

  # Battery: sink projection into `programs.claude-code.agents`
  toHomeManager =
    { from }:
    { sinks, ... }:
    {
      programs.claude-code.agents = toByName (extractAgents sinks.${from.__sink});
    };
}
