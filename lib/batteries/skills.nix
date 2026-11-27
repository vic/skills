# Pure-Nix Yen battery for discovering, filtering, and projecting reusable skill packs.
# Produces `{ type = "skill"; name; path; pack; }` records compatible with `yen.lib.batteries.ai.extensions`.
let
  b = builtins;

  listPackDirs =
    root:
    (
      entries: b.filter (n: entries.${n} == "directory" && b.substring 0 1 n != "_") (b.attrNames entries)
    )
      (b.readDir root);

  discoverPack =
    root: pack:
    (
      dir:
      (
        entries:
        map
          (name: {
            type = "skill";
            inherit name pack;
            path = dir + "/${name}";
          })
          (
            b.filter (n: entries.${n} == "directory" && b.pathExists (dir + "/${n}/SKILL.md")) (
              b.attrNames entries
            )
          )
      )
        (b.readDir dir)
    )
      (root + "/${pack}");

  discoverAll =
    root: packs:
    b.concatLists (map (discoverPack root) (if packs == null then listPackDirs root else packs));

  filterRecords =
    {
      exclude ? [ ],
    }:
    records: b.filter (r: !(b.elem r.name exclude)) records;

  toByName =
    records:
    b.listToAttrs (
      map (r: {
        inherit (r) name;
        value = r.path;
      }) records
    );

  packCatalog =
    root:
    b.listToAttrs (
      map (p: {
        name = p;
        value = toByName (discoverPack root p);
      }) (listPackDirs root)
    );

  extractSkills =
    raw:
    b.filter (e: (e.type or null) == "skill") (
      b.concatLists (map (e: if b.isList e then e else [ e ]) raw)
    );
in
{
  inherit
    listPackDirs
    discoverPack
    discoverAll
    filterRecords
    toByName
    packCatalog
    ;

  # Battery: select skill packs -> list of `{ type = "skill"; name; path; pack; }` records
  select =
    {
      root ? ../../skills,
      packs ? null,
      exclude ? [ ],
    }:
    filterRecords { inherit exclude; } (discoverAll root packs);

  # Battery: sink projection (for `yen.kinds.<k>.sinks.<pool>.homeManager`)
  toHomeManager =
    {
      from,
      target ? "claude",
    }:
    { sinks, ... }:
    (
      skills:
      if target == "claude" then
        { programs.claude-code.skills = toByName skills; }
      else
        {
          home.file = b.listToAttrs (
            map (s: {
              name = ".gemini/skills/${s.name}";
              value = {
                source = s.path;
              };
            }) skills
          );
        }
    )
      (extractSkills sinks.${from.__sink});
}
