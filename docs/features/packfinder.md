# packfinder

Own mod (`packfinder`) that keeps every pack in `resourcepacks/` and `datapacks/` enabled, in a fixed priority order. Third-party packs can stay where the CurseForge app installs them.

## Files

- `mod-src/packfinder/`: git submodule of <https://github.com/soldierdonkey/packfinder> ([submodules](submodules.md)), with its own README, CHANGELOG, LICENSE (MIT) and `.gitignore`. The `mod-src/` paths below are in that repo.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/PackFinder.java`: mod entry point, adds the pack sources on `AddPackFindersEvent`.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/FolderPacks.java`: lists one folder, reads its order file, sorts its packs.
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/mixin/PackRepositoryMixin.java`: applies the order to the selected packs.
- `mod-src/packfinder/src/main/resources/packfinder.mixins.json`, `mod-src/packfinder/build.gradle`, `mod-src/packfinder/settings.gradle`: mixin setup.
- `config/packfinder/resourcepack_order.json`: resource pack priority.
- `mods/packfinder-1.0.0.jar`: built jar.

## How it works

On `AddPackFindersEvent` the mod adds one `RepositorySource` per pack type: `resourcepacks/` for client resources, `datapacks/` for server data (created if missing). It finds zip and folder packs with vanilla's `FolderRepositorySource.discoverPacks` and builds each as a required pack positioned at the top.

| Pack type | Pack ID | Why |
| --- | --- | --- |
| Resource pack | `file/<name>` | Same ID as vanilla's own entry. Sources added by mods run after vanilla's and replace it, so the pack is listed once and can't be disabled. |
| Datapack | `<name>` | No clash with a world's own `file/` datapacks. |

`PackRepositoryMixin` runs after `PackRepository.rebuildSelected` and moves these packs above all other selected packs, in order-file order, whatever order `options.txt` or the world saved.

## Config / tunables

| Key | File | Default | Effect |
| --- | --- | --- | --- |
| `loadOrder` | `config/packfinder/resourcepack_order.json` | `__PACK_ID___assets` | File or folder names, lowest priority first. Unlisted packs load alphabetically below the listed ones. |
| `loadOrder` | `config/packfinder/datapack_order.json` | file absent | Same, for `datapacks/`. |

Edits apply on F3+T (resource packs) or `/reload` (datapacks).

## Changes

- __DATE__: Created from the modpack template. Not yet tested in this instance.

## Gotchas

- Any pack a player drops into `resourcepacks/` or `datapacks/` is forced on. One that needs a missing mod can crash the game at load.
- A pack update that renames its file drops it to the unlisted group until the order file is updated. The log warns `[PackFinder] ... lists <name>, which is not a pack`.
- `mods/packfinder-1.0.0.jar` is tracked in git (a `repo` entry in `mods.json`). Other packs share the source repo, so change the mod there and move this repo's pointer ([submodules](submodules.md#changing-a-submodule-mod)).
- The submodule's `mod_version` is 1.0.1, ahead of the tracked 1.0.0 jar. The next build writes `packfinder-1.0.1.jar` in its place: then run `./fetch.sh --generate` ([fetch](fetch.md)). The tracked jar also predates the license change: it declares `All Rights Reserved`.
- The submodule sets `curseforge_project_id`, so `./publish.sh packfinder` with a CurseForge token uploads to that project, from any pack. A run with no names skips it ([mod-publishing](mod-publishing.md#submodule-mods)).
- Its `build.gradle` lacks the mod template's `mod-src/` check, so a build in a clone elsewhere still writes to `../../mods`.
