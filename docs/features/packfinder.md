# packfinder

Own mod (`packfinder`) that keeps every pack in `resourcepacks/` and `datapacks/` enabled, in a fixed priority order. Third-party packs can stay where the CurseForge app installs them.

## Files

- `mod-src/packfinder/`: git submodule of <https://github.com/soldierdonkey/packfinder> ([submodules](submodules.md)), with its own README, CHANGELOG, LICENSE (MIT) and `.gitignore`. The `mod-src/` paths below are in that repo.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/PackFinder.java`: mod entry point, adds the pack sources on `AddPackFindersEvent`.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/FolderPacks.java`: lists one folder, skips excluded files, logs order-file problems.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/OrderFile.java`: parses an order file (`loadOrder`, `exclude`, `logOrder`, `filter`).
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/Glob.java`: the `*` and `?` wildcards of order-file entries.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/FilteredPackResources.java`: wraps a pack and hides the files its `filter` rules match.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/PackFilter.java`, `PathGlob.java`: one pack's `filter` rules, and their path wildcards (`*`, `?`, `**`).
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/Placement.java`: parses the order file into anchored groups and places the folder's packs in the selection. Pure Java, no game classes.
- `mod-src/packfinder/src/test/java/io/github/soldierdonkey2/packfinder/PlacementTest.java`, `OrderFileTest.java`, `GlobTest.java`, `PathGlobTest.java`: JUnit tests (`./gradlew test`).
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/mixin/PackRepositoryMixin.java`: applies the order to the selected packs.
- `mod-src/packfinder/src/main/resources/packfinder.mixins.json`, `mod-src/packfinder/build.gradle`, `mod-src/packfinder/settings.gradle`: mixin setup.
- `config/packfinder/resourcepack_order.json`: resource pack priority.
- `mods/packfinder-1.4.0.jar`: built jar, version 1.4.0, MIT with `LICENSE` inside.

## How it works

On `AddPackFindersEvent` the mod adds one `RepositorySource` per pack type: `resourcepacks/` for client resources, `datapacks/` for server data (created if missing). It finds zip and folder packs with vanilla's `FolderRepositorySource.discoverPacks` and builds each as a required pack positioned at the top.

| Pack type | Pack ID | Why |
| --- | --- | --- |
| Resource pack | `file/<name>` | Same ID as vanilla's own entry. Sources added by mods run after vanilla's and replace it, so the pack is listed once and can't be disabled. |
| Datapack | `<name>` | No clash with a world's own `file/` datapacks. |

`PackRepositoryMixin` runs at the end of each `PackRepository` method that assigns the selection (`reload`, `setSelected`, `addPack`, `removePack`) and puts these packs at their places in the selection, whatever order `options.txt` or the world saved. `Placement` reads the order file as groups: an entry `@<pack id>` is an **anchor**, naming a selected pack packfinder doesn't own, and the own packs listed before it go directly below that pack. Own packs after the last anchor, then unlisted ones before them, go above all other packs. Other packs keep their order. Because it runs after the selection is assigned, not inside `rebuildSelected`, it also works with Paxi installed, which replaces `rebuildSelected`'s result.

Plain entries are file or folder names; `*` and `?` make a pattern (`Glob`). A pattern takes the matching packs alphabetically at its place, except packs a plain entry names anywhere in the file (a plain name always wins) and packs an earlier pattern took. A pattern that matches nothing warns. Anchors are exact IDs.

```json
{ "loadOrder": ["intstrong_endrem", "@lithostitched/breaks_seed_parity", "my_rebalance"] }
```

Here `intstrong_endrem` loads directly below the built-in `lithostitched/breaks_seed_parity`, and `my_rebalance` on top. Anchor IDs are `Pack.getId()`: for datapacks what `/datapack list` prints without the `(built-in)` or `(world)` note (`vanilla`, `mod:<mod id>`, `fabric`); for resource packs, use `logOrder`.

An anchor that no pack has (mod removed, typo) logs once per change `[PackFinder] <order file> anchors on <id>, which is not a pack; ... Available packs: <ids>`, and the packs before it join the next anchor's group (the top group after the last anchor). Vanilla also rebuilds partial selections while a world loads; an anchor that exists but is missing from such a rebuild only logs at debug.

A file or folder named under `exclude` gets no pack from packfinder; the log line `[PackFinder] Found <n> packs in <folder>; excluded: <names>` lists the ones skipped. Vanilla's own source still lists `resourcepacks/`, so an excluded resource pack stays an optional `file/<name>` pack, off unless a player turns it on. Nothing else reads `datapacks/`, so an excluded datapack doesn't load. `exclude` takes patterns too. A plain name in both `loadOrder` and `exclude` warns and stays excluded.

`filter` hides files inside a pack without editing it. It maps pack names (or `Glob` patterns) to paths from the pack's root; the rules of every matching entry apply:

```json
{ "filter": { "FreshAnimations_*.zip": ["assets/minecraft/optifine/cem/spider*"] } }
```

`FolderPacks` wraps such a pack in `FilteredPackResources`, which acts as if the matching files didn't exist, so the game takes them from the packs below. In a path (`PathGlob`, case-sensitive), `*` and `?` stay within one folder, `**` crosses folders, and `**/` also matches no folder. `pack.mcmeta` is never hidden. Each filtered pack logs `[PackFinder] Filtering <name> with <n> rules`; an entry that matches no pack warns. Unlike the `filter` section of `pack.mcmeta`, which hides files of the packs below, this hides the pack's own files.

With `"logOrder": true` in an order file, each change to the resulting selection is logged as `[PackFinder] <folder> order, lowest priority first:` followed by one numbered line per pack (`(packfinder)` after its own) and a line `available, not selected: <ids>`. Early, partial rebuilds while a world loads are logged too; the last one before the world is the real order.

## Config / tunables

| Key | File | Default | Effect |
| --- | --- | --- | --- |
| `loadOrder` | `config/packfinder/resourcepack_order.json` | `__PACK_ID___assets` | File or folder names or `*`/`?` patterns, lowest priority first, and `@<pack id>` anchors. Unlisted packs load alphabetically on top, below the packs listed after the last anchor. |
| `loadOrder` | `config/packfinder/datapack_order.json` | file absent | Same, for `datapacks/`. |
| `exclude` | both order files | none | File or folder names, or patterns, packfinder leaves alone (see How it works). |
| `filter` | both order files | none | Pack names or patterns, each with a list of paths to hide inside that pack (see How it works). |
| `logOrder` | both order files | `false` | Log the resulting order with pack IDs whenever it changes. |

Edits apply on F3+T (resource packs) or `/reload` (datapacks).

## Changes

- __DATE__: Created from the modpack template, with packfinder 1.4.0. Not yet tested in this instance.
- 1.1.0 (template, 2026-12-11): anchors in the order files. Tested in the Soulrend instance with Paxi taken out: datapacks anchored below `lithostitched/breaks_seed_parity` and `soulrend_core_generated` and resource packs anchored below `fabric` landed directly below them; a missing anchor fell through to the next group. 10 JUnit tests. Published to CurseForge (project 1838668).
- 1.2.0 (template, 2026-12-11): `exclude` in the order files; `loadOrder` is optional. Tested in the Soulrend instance with Paxi taken out: Quark's and Furnish's zips were skipped and still offered as `file/` packs, an excluded datapack didn't load, anchors still worked. 15 JUnit tests. Published to CurseForge (project 1838668).
- 1.3.0 (template, 2026-12-11): wildcards in `loadOrder` and `exclude`, `logOrder`, and the order applied with Paxi installed (the mixin moved from `rebuildSelected` to the methods that assign the selection). Tested in the Soulrend instance with Paxi installed: packs anchored on a built-in pack and on the Paxi pack `soulrend_custom_attributes`, a wildcard pair and a wildcard resource pack below `fabric` all landed directly below their anchors; `Quark *.zip` excluded Quark's zip; `logOrder` printed both orders. 24 JUnit tests. Published to CurseForge (project 1838668); the submodule's `mod_version` is now 1.3.1 for the next build.
- 1.4.0 (template, 2026-12-29): `filter` in the order files. Jar built from the submodule's 1.4.0 commit (`cb4494e`); the pointer is one commit later, where `mod_version` is 1.4.1 for the next build. 29 JUnit tests pass. Headless load to the title screen in a generated pack (Forge 47.4.28, no other mods) passed in 14 s with 0 ERROR lines: of two resource packs with a broken `sounds.json`, only the unfiltered one logged `Invalid sounds.json`, and a `filter` entry without a match warned. Joining a world and datapack filters weren't tested there; the mod's commit message reports both in the Soulrend instance.

## Gotchas

- Any pack a player drops into `resourcepacks/` or `datapacks/` is forced on. One that needs a missing mod can crash the game at load.
- A pack update that renames its file drops it to the unlisted group until the order file is updated, unless a pattern matches it (`"FreshAnimations_*.zip"`). The log warns `[PackFinder] ... lists <name>, which is not a pack`.
- `mods/packfinder-1.4.0.jar` is tracked in git (a `repo` entry in `mods.json`). Other packs share the source repo, so change the mod there and move this repo's pointer ([submodules](submodules.md#changing-a-submodule-mod)).
- Before 1.3.0, Paxi's mixin (it cancels `PackRepository.rebuildSelected` at HEAD) skipped packfinder's order. A mod that cancels `reload`, `setSelected`, `addPack` or `removePack` the same way would still skip it.
- `filter` hides whole files only, and a texture's animation file is separate: use `name.png*` to hide both. It doesn't apply to packs under `exclude`.
- Mods that write a pack into `resourcepacks/` at launch get it force-loaded, on top as an unlisted pack, unless it is under `exclude`. Seen in Soulrend: Quark (`Quark Programmer Art.zip`) and Furnish (`Furnish Door Knock Silencer.zip`). Also name such a zip in `.gitignore`, so `./fetch.sh --generate` doesn't look for a download source.
- The submodule sets `curseforge_project_id`, so `./publish.sh packfinder` with a CurseForge token uploads to that project, from any pack. A run with no names skips it ([mod-publishing](mod-publishing.md#submodule-mods)).
- Its `build.gradle` lacks the mod template's `mod-src/` check, so a build in a clone elsewhere still writes to `../../mods`.
