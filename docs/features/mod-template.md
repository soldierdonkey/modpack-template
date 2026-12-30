# mod-template

Starting point for new custom __PACK_NAME__ mods (Forge 1.20.1, ForgeGradle 6), plus a script that stamps out a new mod from it. Add `--dev` for a dev-only mod (debug tooling that never ships), or `--standalone` for a mod in its own repo. Ported from the Soulrend development instance's template via Winterheart.

## Files

- `mod-src/_template/`: the template. It is not a buildable mod itself, because it contains `__MOD_*__` placeholders.
- `mod-src/_template/new-mod.sh`: scaffolding script, including standalone repo creation.
- `tools/new_mod/Cargo.toml`, `tools/new_mod/Cargo.lock`, `tools/new_mod/src/main.rs`: Rust helper with the script's text edits (placeholders, `--dev`, `--standalone`, `.gitignore`). No crate dependencies.
- `mod-src/_template/build.gradle`: ForgeGradle build. It includes the `copyJarToMods` task and a CurseForge block fenced by `// ---- CurseForge publishing` … `// ---- end CurseForge publishing ----`.
- `mod-src/_template/gradle.properties`: versions (MC 1.20.1, Forge __FORGE_VERSION__) and mod metadata placeholders. Group `__GROUP__.<mod_id>`, author `__AUTHOR__`.
- `mod-src/_template/settings.gradle`, `gradlew`, `gradlew.bat`, `gradle/wrapper/`: Gradle 8.8 wrapper.
- `mod-src/_template/src/main/java/__GROUP_PATH__/__MOD_ID__/__MOD_CLASS__.java`: `@Mod` entry point, logger only.
- `mod-src/_template/src/main/resources/META-INF/mods.toml`: forge + minecraft deps, with commented examples of a load-after dependency and of `displayTest`.
- `mod-src/_template/src/main/resources/pack.mcmeta`: `pack_format` 15.
- `mod-src/_template/src/main/resources/assets/__MOD_ID__/lang/en_us.json`, `…/data/__MOD_ID__/.gitkeep`: empty asset/data roots.
- `mod-src/_template/README.md`, `mod-src/_template/CHANGELOG.md`: skeletons.

## How it works

```sh
cd mod-src
./_template/new-mod.sh __PACK_ID___foo "__PACK_NAME__: Foo" "One-line description."           # shipped mod
./_template/new-mod.sh __PACK_ID___debug "__PACK_NAME__: Debug" "Dev tools." --dev            # dev-only mod
./_template/new-mod.sh foo "Foo" "One-line description." --standalone                  # own repo + submodule
```

The script needs `cargo` on PATH: it builds `tools/new_mod` before creating anything. It copies the template to `mod-src/<mod_id>/` (see [Standalone mods](#standalone-mods) for the difference there) and replaces:

| Placeholder | Becomes |
| --- | --- |
| `__MOD_ID__` | The `mod_id` argument (lowercase letters, digits, `_`). Also used for the Java package `__GROUP__.<mod_id>`, the asset/data namespace and the jar name. |
| `__MOD_CLASS__` | `mod_id` in CamelCase (`foo_bar` → `FooBar`) |
| `__MOD_NAME__`, `__MOD_DESCRIPTION__` | The other two arguments |

Then fill in the TODOs. If the mod id doesn't start with `__PACK_ID__`, add `!mods/<mod_id>-*.jar` to `.gitignore` (see [fetch](fetch.md)). `mod-src/*/build/`, `.gradle/`, `run/` and `bin/` are already gitignored. The `build` task copies the reobfuscated jar into `mods/`, replacing older `<mod_id>-*.jar` files; the copy is skipped when the mod folder's parent isn't `mod-src/`. Build with JDK 17 or 21:

```sh
cd mod-src/<mod_id> && JAVA_HOME=/Library/Java/JavaVirtualMachines/temurin-21.jdk/Contents/Home ./gradlew build
```

Useful patterns:

- JSON config as an `AddReloadListenerEvent` listener, so datapacks can override it and `/reload` picks it up.
- Optional mods behind `ModList.isLoaded`, kept in a `compat/` package.
- `ordering="AFTER"` in `mods.toml` when the mod's data must override another mod's data.
- A small static API class (like `XyzApi`) when another mod should call this one (compile against it: see the `compileOnly files('../<mod>/build/classes/java/main')` lines the new mods' `build.gradle` get from `newmod.sh`).

### Dev-only mods

> **⚠ Dev-only mods must never ship.** They are tools for the development instance and must not end up in the exported modpack.

`--dev` produces that variant:

- no `net.darkhax.curseforgegradle` plugin, no `publishCurseForge` task, no `curseforge_project_id`
- `displayTest="IGNORE_ALL_VERSION"` in `mods.toml`, so servers and other clients don't need the mod
- the README gets the "do not ship" banner

Checklist for every dev-only mod:

1. Untick its jar in the CurseForge export dialog.
2. Mark it **Dev-only: never include in the export, not on CurseForge** in its [feature-map.md](../feature-map.md#our-own-mods) row and in its feature doc.
3. Guard client code with `FMLEnvironment.dist == Dist.CLIENT` and use client commands, so nothing runs on a server.
4. Don't give it a CurseForge project. If it ever needs to ship, create a normal mod from the template instead of removing the banner.

### Standalone mods

`--standalone` creates a mod in its own GitHub repo, mounted here as a [submodule](submodules.md). The mod must meet the [submodule criteria](submodules.md#criteria).

```
new-mod.sh <mod_id> "<Mod Name>" "<description>" --standalone [--private] [--dev]
```

1. Checks, before creating anything: the id isn't `__PACK_ID__` and doesn't start with `__PACK_ID___`; the instance root is a git repo; `.gitmodules` has no unstaged changes; git has no tracked files or leftover submodule at `mod-src/<mod_id>`; `gh` is logged in; the account has no repo named `<mod_id>`.
2. Warns that a new repository will be created, shows its URL, visibility and the criteria, and waits for `y`. Anything else creates nothing. Without an interactive terminal it stops; there is no flag to skip this.
3. Scaffolds in a temporary folder. The README drops the __PACK_NAME__ wording, and the mod gets its own `.gitignore` and `.gitattributes`.
4. Commits, creates `<gh account>/<mod_id>` (public unless `--private`), pushes `main`, and adds it as a submodule at `mod-src/<mod_id>`.
5. Adds `!mods/<mod_id>-*.jar` to `.gitignore`.

Nothing is committed in this repo; `.gitmodules` and the submodule are staged. If a step fails after the repo was created, the script keeps the temporary folder and prints how to finish or undo.

No `LICENSE` file is added: `mod_license` stays `All Rights Reserved` until you change it.

## Config / tunables

| Key | File | Default | Effect |
| --- | --- | --- | --- |
| `mod_id`, `mod_name`, `mod_version`, `mod_description` | `mod-src/<mod_id>/gradle.properties` | set by `new-mod.sh` | Metadata expanded into `mods.toml` and `pack.mcmeta` |
| `forge_version`, `minecraft_version` | `mod-src/<mod_id>/gradle.properties` | __FORGE_VERSION__ / 1.20.1 | Keep in step with the instance (`minecraftinstance.json`) |
| `--private` | command line, with `--standalone` | off (public) | Visibility of the new repo |
| `curseforge_project_id` | `mod-src/<mod_id>/gradle.properties` | empty | Required before `publishCurseForge`; see [mod-publishing](mod-publishing.md). Not present with `--dev`. |

## Changes

- 2026-12-29 (template): the text edits moved from inline Python to `tools/new_mod` (Rust), so Python is no longer needed. Files with CRLF line endings keep them. Tested on macOS: normal, `--dev` and `--standalone` mods (against a stand-in for GitHub) are identical to the Python version's. Not run on Windows.
- __DATE__: Created from the modpack template. Not yet tested in this instance.

## Gotchas

- `--standalone` refuses to run in the unfilled modpack template, where `__PACK_ID__` has no value yet.
- The template itself isn't a buildable project (it has placeholders in paths and files). Always scaffold first.
- Gradle 8.8 needs JDK 17 or 21. A newer default JDK fails with `Unsupported class file major version`. Set `JAVA_HOME`.
- A new mod is a new feature. Add `docs/features/<feature-name>.md`, a row in [feature-map.md](../feature-map.md), a row in the index in [docs/README.md](../README.md), and a CHANGELOG line if the change is player-visible.
- The `--dev` edits are text substitutions on the template. If the CurseForge fence markers in `build.gradle` change, or the README lines it rewrites, update `tools/new_mod/src/main.rs` too.
