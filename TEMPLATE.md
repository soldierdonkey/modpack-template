# Modpack template

Skeleton for a new modpack development repository, based on the Winterheart repo's layout. `new-pack.sh` copies it into a CurseForge instance folder and fills in the placeholders. The result is a repo with the same rules, docs layout and tooling as Winterheart, with no pack content.

This file, `new-pack.sh`, `restructure/`, `tools/new_pack/` and `tools/unpack_mrpack/` stay here and are not copied. Everything else that git tracks in this folder is the skeleton.

To move a modpack that already exists into this layout, follow [restructure/README.md](restructure/README.md).

## Create a pack

Needs git and [Rust](https://rustup.rs): `new-pack.sh` builds its helper in `tools/new_pack/` with cargo.

> **Windows:** run the `.sh` scripts in Git Bash. See the [README note](README.md#getting-started) for details.

1. Create the instance in the CurseForge app (Minecraft 1.20.1, Forge 47.x) and launch it once, so Forge and its libraries are installed.
2. From this folder:

   ```sh
   ./new-pack.sh ../Frostbite frostbite "Frostbite" --description "A frozen-sea survival pack."
   ```

3. Follow the steps it prints: build the core mod, run `./fetch.sh --generate`, run a headless smoke test, fill in the TODOs, and commit.

`./new-pack.sh --help` lists the options (`--author`, `--group`, `--forge`, `--rcon-port`, `--no-git`, `--force-version`). The script refuses to start if the target is already a git repo or if any skeleton file already exists there, so it never overwrites anything.

The script copies only the files git tracks (`git ls-files`), so untracked and ignored leftovers such as `tools/fetch/target/`, Gradle `build/` folders or editor files are never copied, while tracked files that `.gitignore` also matches (`mods/packfinder-*.jar`) are. It warns if tracked files have uncommitted changes and copies their working-copy content, so template edits can be tried before they are committed. A tracked file deleted in the working copy is skipped with a warning.

Submodules are not copied as files. The script adds each one to the new pack from its own repo, at the commit the template records, and stages it. It checks that it can fetch them before copying anything, so it needs network access, and this folder must be a git clone (it doesn't need its own submodules checked out). With `--no-git` it leaves them out and prints the commands to add them.

## What a new pack gets

| Path | Copied from Winterheart as | Feature doc |
| --- | --- | --- |
| `AGENTS.md`, `CLAUDE.md` | Same rules, with the pack's names | [agent-commands](docs/features/agent-commands.md) |
| `README.md`, `CHANGELOG.md`, `THIRD_PARTY_NOTICES.md` | Skeletons | |
| `.gitignore`, `.gitattributes` | Generic sections only. Winterheart's mod-specific config lines are left out. | |
| `.claude/skills/`, `.claude/settings.json` | `/resolve` extended and made a skill; `/detailed-complete` and `/bulk-todo` adapted from soulrend-rust-edition; `/quick-complete` and `/review-todo` new in the template | [agent-commands](docs/features/agent-commands.md) |
| `docs/` | `README.md` (feature index), `feature-map.md`, `data-map.md`, `TODO.md`, `_template.md`, `todo/`, `audits/`, and the feature docs listed in this table | |
| `mod-src/_template/`, `tools/new_mod/` | Mod template + `new-mod.sh` and its Rust helper, with group, author and pack name filled in | [mod-template](docs/features/mod-template.md) |
| `mod-src/<pack_id>/` | New core mod: scaffolded with `new-mod.sh`, plus run-pack's command listener (`remote/`) | [core](docs/features/core.md) |
| `mod-src/packfinder/`, `mods/packfinder-1.4.0.jar` | Submodule of [packfinder](https://github.com/soldierdonkey/packfinder) at the template's commit, and the tracked jar | [packfinder](docs/features/packfinder.md) |
| `datapacks/<pack_id>_core/` | Empty starter datapack with `pack.properties`, README, CHANGELOG | [core](docs/features/core.md) |
| `resourcepacks/<pack_id>_assets/` | Empty in-house resource pack | [resource-packs](docs/features/resource-packs.md) |
| `config/packfinder/resourcepack_order.json`, `defaultconfigs/` | Order file listing the assets pack, empty folder | [mod-configs](docs/features/mod-configs.md) |
| `fetch.sh`, `mods.json`, `tools/fetch/` | Rust tool; cache and user agent renamed per pack. `mods.json` starts with packfinder only. | [fetch](docs/features/fetch.md) |
| `generate-instance.sh`, `tools/generate_instance/` | Rust tool. New in the template, not from Winterheart. Pack name and Forge version filled in. | [instance-file](docs/features/instance-file.md) |
| `run-pack.sh`, `tools/run_pack/` | Rust tool; listener port and env var renamed per pack | [run-pack](docs/features/run-pack.md) |
| `publish.sh`, `tools/scripts/publish/` | Names changed. Unlike Winterheart, submodule mods are published only when named. | [mod-publishing](docs/features/mod-publishing.md) |
| `update-pointers.sh` | Unchanged apart from a check for an empty `.gitmodules` | [submodules](docs/features/submodules.md) |

Not copied: Winterheart's pack content (its other mods, datapacks, configs, plot, todos) and its pack-specific generators (`python/core/`, `python/structures/`, …), as well as `tools/guide_editor` and `tools/worldpainter`.

## Placeholders

`new-pack.sh` replaces these in file contents and paths:

| Placeholder | Becomes | Example |
| --- | --- | --- |
| `__PACK_ID__` | `pack_id` argument: mod id, Java package, namespace, datapack prefix | `frostbite` |
| `__PACK_NAME__` | Display name argument | `Frostbite` |
| `__PACK_CLASS__` | `pack_id` in CamelCase: the core mod's main class | `Frostbite` |
| `__PACK_UPPER__` | `pack_id` uppercased: the `<PACK>_RCON` env var | `FROSTBITE` |
| `__PACK_DESCRIPTION__` | `--description` | |
| `__AUTHOR__` | `--author`, else `git config user.name` | |
| `__GROUP__` | `--group`, else `io.github.<author>` | `io.github.someone` |
| `__GROUP_PATH__` | The group as a folder path (paths only) | `io/github/someone` |
| `__FORGE_VERSION__` | `--forge`, else `baseModLoader` from `minecraftinstance.json`, else `47.4.10` | `47.4.10` |
| `__RCON_PORT__` | `--rcon-port`, else 25578 (Soulrend uses 25576, Winterheart 25577) | `25578` |
| `__DATE__` | Today, for the first Changes entry of each feature doc | `2026-11-28` |

`__MOD_ID__`, `__MOD_CLASS__`, `__MOD_NAME__` and `__MOD_DESCRIPTION__` are left alone: they belong to `mod-src/_template/` and are filled by `new-mod.sh` when a mod is created. `mod-src/_core/` holds the core mod's sources; `new-pack.sh` merges them into the scaffolded core mod and deletes the folder.

## Fixed choices

- Minecraft 1.20.1, Forge 47.x, ForgeGradle 6, Gradle 8.8, JDK 17 or 21. Pack formats are 15. Another version needs changes to `mod-src/_template/gradle.properties`, the `pack.mcmeta` files, `tools/scripts/publish/build.gradle` (`addGameVersion`) and the Java in `mod-src/`.
- run-pack also supports Windows (untested there), unlike Winterheart's, which is macOS only.
- packfinder loads every pack in `datapacks/` and `resourcepacks/`.

## Keeping it in step with Winterheart

The tooling is a copy, not a link. When `tools/fetch`, `tools/run_pack`, `publish.sh`, `update-pointers.sh`, `mod-src/_template`, the `remote/` listener or `AGENTS.md` change in Winterheart, port the change here by hand, keeping the placeholders. To find what Winterheart still has that this template doesn't, grep the template for `winterheart`: it should only appear in the port-number and history notes.

`mod-src/packfinder` is a submodule, so nothing is ported by hand. To move the template to its latest commit, run `git submodule update --remote mod-src/packfinder`, put a jar built from it in `mods/` (updating `mods.json` and the `1.0.0` file names if the version changed), and commit both.
