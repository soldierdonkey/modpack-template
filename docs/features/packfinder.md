# packfinder

Own mod (`packfinder`) that keeps every pack in `resourcepacks/` and `datapacks/` enabled, in a fixed priority order. Third-party packs can stay where the CurseForge app installs them.

## Files

- `mod-src/packfinder/`: git submodule of <https://github.com/soldierdonkey/packfinder> ([submodules](submodules.md)), with its own README, CHANGELOG, LICENSE (MIT) and `.gitignore`. The `mod-src/` paths below are in that repo.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/PackFinder.java`: mod entry point, adds the pack sources on `AddPackFindersEvent`.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/FolderPacks.java`: lists one folder, skips excluded files, logs order-file problems.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/OrderFile.java`: parses an order file (`loadOrder`, `exclude`).
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/Placement.java`: parses the order file into anchored groups and places the folder's packs in the selection. Pure Java, no game classes.
- `mod-src/packfinder/src/test/java/io/github/soldierdonkey2/packfinder/PlacementTest.java`, `OrderFileTest.java`: JUnit tests (`./gradlew test`).
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/mixin/PackRepositoryMixin.java`: applies the order to the selected packs.
- `mod-src/packfinder/src/main/resources/packfinder.mixins.json`, `mod-src/packfinder/build.gradle`, `mod-src/packfinder/settings.gradle`: mixin setup.
- `config/packfinder/resourcepack_order.json`: resource pack priority.
- `mods/packfinder-1.2.0.jar`: built jar, version 1.2.0, MIT with `LICENSE` inside.

## How it works

On `AddPackFindersEvent` the mod adds one `RepositorySource` per pack type: `resourcepacks/` for client resources, `datapacks/` for server data (created if missing). It finds zip and folder packs with vanilla's `FolderRepositorySource.discoverPacks` and builds each as a required pack positioned at the top.

| Pack type | Pack ID | Why |
| --- | --- | --- |
| Resource pack | `file/<name>` | Same ID as vanilla's own entry. Sources added by mods run after vanilla's and replace it, so the pack is listed once and can't be disabled. |
| Datapack | `<name>` | No clash with a world's own `file/` datapacks. |

`PackRepositoryMixin` runs after `PackRepository.rebuildSelected` and puts these packs at their places in the selection, whatever order `options.txt` or the world saved. `Placement` reads the order file as groups: an entry `@<pack id>` is an **anchor**, naming a selected pack packfinder doesn't own, and the own packs listed before it go directly below that pack. Own packs after the last anchor, then unlisted ones before them, go above all other packs. Other packs keep their order.

```json
{ "loadOrder": ["intstrong_endrem", "@lithostitched/breaks_seed_parity", "my_rebalance"] }
```

Here `intstrong_endrem` loads directly below the built-in `lithostitched/breaks_seed_parity`, and `my_rebalance` on top. Anchor IDs are `Pack.getId()`: for datapacks what `/datapack list` prints without the `(built-in)` or `(world)` note (`vanilla`, `mod:<mod id>`, `fabric`); resource pack IDs appear only in the warning below.

An anchor that no pack has (mod removed, typo) logs once per change `[PackFinder] <order file> anchors on <id>, which is not a pack; ... Available packs: <ids>`, and the packs before it join the next anchor's group (the top group after the last anchor). Vanilla also rebuilds partial selections while a world loads; an anchor that exists but is missing from such a rebuild only logs at debug.

A file or folder named under `exclude` gets no pack from packfinder; the log line `[PackFinder] Found <n> packs in <folder>; excluded: <names>` lists the ones skipped. Vanilla's own source still lists `resourcepacks/`, so an excluded resource pack stays an optional `file/<name>` pack, off unless a player turns it on. Nothing else reads `datapacks/`, so an excluded datapack doesn't load. A name in both `loadOrder` and `exclude` warns and stays excluded.

## Config / tunables

| Key | File | Default | Effect |
| --- | --- | --- | --- |
| `loadOrder` | `config/packfinder/resourcepack_order.json` | `__PACK_ID___assets` | File or folder names, lowest priority first, and `@<pack id>` anchors. Unlisted packs load alphabetically on top, below the packs listed after the last anchor. |
| `loadOrder` | `config/packfinder/datapack_order.json` | file absent | Same, for `datapacks/`. |
| `exclude` | both order files | none | File or folder names packfinder leaves alone (see How it works). |

Edits apply on F3+T (resource packs) or `/reload` (datapacks).

## Changes

- __DATE__: Created from the modpack template, with packfinder 1.2.0. Not yet tested in this instance.
- 1.1.0 (template, 2026-12-11): anchors in the order files. Tested in the Soulrend instance with Paxi taken out: datapacks anchored below `lithostitched/breaks_seed_parity` and `soulrend_core_generated` and resource packs anchored below `fabric` landed directly below them; a missing anchor fell through to the next group. 10 JUnit tests. Published to CurseForge (project 1838668); published as 1.1.0.
- 1.2.0 (template, 2026-12-11): `exclude` in the order files; `loadOrder` is optional. Tested in the Soulrend instance with Paxi taken out: Quark's and Furnish's zips were skipped and still offered as `file/` packs, an excluded datapack didn't load, anchors still worked. 15 JUnit tests. Published to CurseForge (project 1838668); the submodule's `mod_version` is now 1.2.1 for the next build.

## Gotchas

- Any pack a player drops into `resourcepacks/` or `datapacks/` is forced on. One that needs a missing mod can crash the game at load.
- A pack update that renames its file drops it to the unlisted group until the order file is updated. The log warns `[PackFinder] ... lists <name>, which is not a pack`.
- `mods/packfinder-1.2.0.jar` is tracked in git (a `repo` entry in `mods.json`). Other packs share the source repo, so change the mod there and move this repo's pointer ([submodules](submodules.md#changing-a-submodule-mod)).
- Paxi's mixin cancels `PackRepository.rebuildSelected` at HEAD, which skips `PackRepositoryMixin`: with Paxi installed, packfinder's packs load but its order (anchors included) isn't applied. Remove Paxi before testing the order.
- Mods that write a pack into `resourcepacks/` at launch get it force-loaded, on top as an unlisted pack, unless it is under `exclude`. Seen in Soulrend: Quark (`Quark Programmer Art.zip`) and Furnish (`Furnish Door Knock Silencer.zip`). Also name such a zip in `.gitignore`, so `./fetch.sh --generate` doesn't look for a download source.
- The submodule sets `curseforge_project_id`, so `./publish.sh packfinder` with a CurseForge token uploads to that project, from any pack. A run with no names skips it ([mod-publishing](mod-publishing.md#submodule-mods)).
- Its `build.gradle` lacks the mod template's `mod-src/` check, so a build in a clone elsewhere still writes to `../../mods`.
