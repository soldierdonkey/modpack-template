# Example: a repo made from a CurseForge instance (MinTech)

[MinTech](https://github.com/soldierdonkey/Mintech) restructured with the [workflow](README.md), path A. Rehearsed on 2026-11-29 on a scratch copy: HEAD `3ab9363` plus its uncommitted editor changes, committed first. The real repo was not changed. The template had a `python/` folder at the time; generators now go in `tools/scripts/<area>/`, so read `python/materials/` below as `tools/scripts/materials/` (one level deeper, so relative roots need one more `..`).

## Starting point

Minecraft 1.20.1, Forge 47.4.10. 525 tracked files in 5 commits: the instance folder, committed nearly as it was.

| Tracked | Size | What it is |
| --- | --- | --- |
| `mods/` | 56 MB | 30 third-party jars |
| `saves/` | 17 MB | A test world |
| `.vscode/` | 9 MB | Files ProbeJS generates |
| `local/`, `logs/`, `crash-reports/`, `screenshots/` | 2 MB | Runtime output |
| `minecraftinstance.json`, `usercache.json`, `options.txt`, … | | Launcher and per-player files |
| `config/` | | Settings, **including both global packs** under `config/paxi/` |
| `mintech/`, `textures_src/` | | A Python generator (items, textures, ore worldgen), its JSON config and source images |
| `kubejs/` | | Scripts that register the items and recipes |
| `tools/pixel-grid/` | | A small VS Code extension |

The repo's `.gitignore` already listed many of these, but ignoring a file doesn't untrack it.

## Decisions

| Topic | Decision |
| --- | --- |
| Pack ID | `mintech`, the namespace the items already use |
| Git history | Keep. `.git` stays about 88 MB. |
| Test world `saves/New World` | Untrack |
| KubeJS scripts | Keep in `kubejs/`; porting them to the core mod is a later todo |
| Paxi | Replace with packfinder |
| Generator | `mintech/` and `textures_src/` become `python/materials/` |
| `tools/pixel-grid/` | Leave in place and record it in the feature map |

## 0. Baseline

On the untouched copy, joining a copy of the test world (`saves/Smoke Test`):

| Measure | Value |
| --- | --- |
| Load and join | Pass, 12 s |
| `/ERROR]` lines in `logs/latest.log` | 1 (FancyMenu, `trender` namespace) |
| `[mintech] registered … items` / `blocks` | 210 / 10 |
| `[mintech] added … recipes` | 296 |
| `Error parsing recipe` in `logs/kubejs/server.log` | 48 |

The recipe warnings are an existing bug. The restructure should keep the number at 48, not fix it.

## 1. Skeleton

`$STAGE` is an empty scratch folder and `$PACK` the MinTech copy.

```sh
./new-pack.sh "$STAGE" mintech "MinTech" --forge 47.4.10 --rcon-port 25579 --no-git
```

The collision check found one file: `./.gitignore`. After `rsync`:

```sh
cd "$PACK"
git submodule add -b main https://github.com/soldierdonkey/packfinder.git mod-src/packfinder
git -C mod-src/packfinder checkout -q <commit that new-pack.sh printed>
git add mod-src/packfinder
```

## 2. `.gitignore`

`rsync` had kept MinTech's old file, so the template's was copied over it, and these old lines were added back:

```gitignore
# under "Mods not shipped with the pack"
mods/cipherwright-0.3.0-1.20.1.jar
mods/dumpeverything-1.0-SNAPSHOT.jar

# This pack's runtime files
config/asyncparticles/asyncparticles-mixin.properties
config/chloride-client.json
config/fabric/indigo-renderer.properties
config/flywheel-client.toml
config/indigo-renderer.properties
config/ironchests/defaults.properties
config/packetfixer.properties
config/vmp.properties
/emi.json
att-debug/
patchouli-books/
foolproof.json
nutritionalbalance.data
rhino.local.properties
libEffekseerNativeForJava.dylib
/EffekseerNativeForJava.dll

# Material editor (python/materials)
python/materials/editor/state.json
python/materials/editor/preview_sheet.png
python/materials/editor/.venv/
```

Dropped: duplicates, individual `.mixin.out/` class paths, `saves/*` with `!saves/New World/`, and the old `mintech/` paths.

## 3. Manifest and untracking

```
$ ./fetch.sh --generate
mods: 31 files (29 curseforge, 1 modrinth, 0 manual, 1 repo)
```

Entity Culling's author opts out of third-party CurseForge downloads; Modrinth had the same file. (This first run was before the core mod was built.)

`git ls-files -ci --exclude-standard` then listed 202 files. One of them was wrong: `config/fancymenu/options.txt` is a real setting, caught by an `options.txt` pattern that matched at any depth. The template had that pattern at the time and now anchors it. The fix in the rehearsal:

```diff
-options.txt
+/options.txt
```

```sh
git ls-files -ci --exclude-standard -z | xargs -0 git rm -q --cached --
```

201 files untracked: 98 in `local/`, 30 jars, 30 world files, the `.vscode/` and log files, and the launcher and per-player files.

## 4. Replace Paxi

Paxi loaded one datapack and one resource pack from `config/paxi/`.

```sh
git mv config/paxi/datapacks/mintech_worldgen datapacks/mintech_worldgen
git mv config/paxi/resourcepacks/mintech_textures resourcepacks/mintech_textures
git rm -r config/paxi                  # the two load order files
```

Both names already fit `<pack_id>_<area>`. `config/packfinder/resourcepack_order.json` became:

```json
{
  "loadOrder": [
    "mintech_assets",
    "mintech_textures"
  ]
}
```

One datapack beside the starter pack needs no order file.

Only Paxi depended on YUNG's API (checked in each jar's `META-INF/mods.toml`), so `Paxi-1.20-Forge-4.0.jar` and `YungsApi-1.20-Forge-4.0.6.jar` were both removed. On a real instance, remove them in the CurseForge app.

## 5. Move the generator

**The game reads this folder.** `kubejs/startup_scripts/mintech_items.js` loads `mintech/mintech.json` at startup, so moving the folder alone would register no items.

```sh
git mv mintech python/materials
git mv textures_src python/materials/textures_src
```

| File | Change |
| --- | --- |
| `kubejs/startup_scripts/mintech_items.js` | `CONFIG_DIR = 'mintech/'` → `'python/materials/'` |
| `python/materials/mintech.json` | `meta.root`: `".."` → `"../.."` |
| `python/materials/worldgen.json` | `output.root`: `"config/paxi/datapacks"` → `"datapacks"` |
| `python/materials/textures.json` | `output.root`: `"config/paxi/resourcepacks"` → `"resourcepacks"` |
| `python/materials/ores.json` | Four image paths: `textures_src/…` → `python/materials/textures_src/…` |
| Comments and help text in the scripts | Old paths → new |

A missed path doesn't always fail. In the rehearsal, while `worldgen.json` still had its old `output.root`, the worldgen generator reported success and recreated `config/paxi/`. The texture generator failed with `FileNotFoundError` on `textures_src/vanilla/stone.png`.

Then pack metadata (`README.md`, `CHANGELOG.md`, `pack.properties`) was copied into both moved packs and renamed, and both generators were run:

```sh
python3 python/materials/mintech_textures.py
python3 python/materials/mintech_worldgen.py
git add -A datapacks resourcepacks config
git diff -M --cached --name-status pre-restructure -- config/paxi datapacks/mintech_worldgen resourcepacks/mintech_textures |
  grep -v -e '^R100' -e 'hash.txt'
```

Both generators re-rendered their output. Of the 246 files they had produced before, 15 differ: the generators' own `hash.txt` records, which include a hash of the script and its config. Every other file is byte-identical. The `grep` leaves only the removed Paxi order files and the new metadata files.

## 6. Core mod and final manifest

```sh
(cd mod-src/mintech && JAVA_HOME=$(/usr/libexec/java_home -v 21) ./gradlew build)
./fetch.sh --generate
```

```
+ mods/mintech-1.0.0.jar (Repo)
- mods/Paxi-1.20-Forge-4.0.jar
- mods/YungsApi-1.20-Forge-4.0.6.jar
mods: 30 files (27 curseforge, 1 modrinth, 0 manual, 2 repo)
```

## 7. Docs

Not done in the rehearsal. These are the rows MinTech would add to `docs/feature-map.md`, each with its feature doc and index row:

| Feature | Path | What it does |
| --- | --- | --- |
| materials | `python/materials/`, `kubejs/startup_scripts/mintech_items.js`, `kubejs/server_scripts/mintech_recipes.js`, `datapacks/mintech_worldgen/`, `resourcepacks/mintech_textures/` | Data-driven items, blocks, recipes, textures and ore worldgen |
| pixel-grid | `tools/pixel-grid/` | VS Code extension for editing ASCII textures |

Also due:

- `AGENTS.md`: note that `kubejs/` scripts are a known exception to "logic goes in a mod".
- `docs/todo/materials-port-kubejs.md` and its `docs/TODO.md` row.
- Decide whether to delete the KubeJS sample files (`client_scripts/example.js`, `assets/kubejs/textures/`).

## Result

| Check | Result |
| --- | --- |
| Tracked files | 525 → 423, none of them ignored |
| Fresh clone, then `./fetch.sh` with an empty cache | 28 downloaded; all 30 jars byte-identical; `--check` passes |
| Load and join | Pass, 13 s |
| `/ERROR]` lines | 1, the same one |
| Items / blocks / recipes / recipe warnings | 210 / 10 / 296 / 48, all as before |
| `datapack list enabled` | Includes `mintech_core` and `mintech_worldgen` |
| Resource packs | `file/mintech_assets`, `file/mintech_textures` loaded |

The existing world also logged `Missing data pack mod:paxi` and `mod:yungsapi`. That is expected once after removing a mod.

Not tested: the material editor GUI (its `.venv` has to be recreated after the move), the VS Code extension, `./publish.sh`, in-game appearance, and new ore generation in unexplored chunks.
