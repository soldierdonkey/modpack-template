# mod-publishing

`./publish.sh` builds our mods (`mod-src/`) and our datapacks and resource packs, and uploads them to CurseForge with a `publishCurseForge` Gradle task (plugin `net.darkhax.curseforgegradle` 1.1.28). Mod jars also replace the ones in `mods/`. Ported from the Soulrend development instance via Winterheart.

## Files

- `publish.sh`: the command.
- `mod-src/*/build.gradle`: each mod's `publishCurseForge` (from the template).
- `mod-src/*/gradle.properties`: `curseforge_project_id`, `curseforge_release_type`, `mod_version`.
- `tools/scripts/publish/build.gradle`, `tools/scripts/publish/settings.gradle`: shared Gradle project that zips one pack (`packZip`) and uploads it.
- `datapacks/__PACK_ID___*/pack.properties`, `resourcepacks/__PACK_ID___assets/pack.properties`: pack name, version, `curseforge_project_id`, release type.
- `datapacks/__PACK_ID___*/README.md`, `resourcepacks/__PACK_ID___assets/README.md`: what each pack does and needs; the text for its CurseForge description.
- `datapacks/__PACK_ID___*/CHANGELOG.md`, `resourcepacks/__PACK_ID___assets/CHANGELOG.md`: release notes.

## How it works

```
./publish.sh                                # every mod and pack, except submodule mods
./publish.sh __PACK_ID__ __PACK_ID___core   # only these
```

A name is a mod (`mod-src/<name>/`) or a pack folder with a `pack.properties` in `datapacks/` or `resourcepacks/`. Packs without that file, including third-party ones, are never touched. An unknown name stops the run before anything is built.

### Submodule mods

A [submodule](submodules.md) mod is built and uploaded only when named. Naming one that isn't checked out stops the run.

A run with no names checks each checked-out submodule mod that has a `publishCurseForge` task. For each one with unpublished edits it ends with:

```
Submodule <mod_id> was updated. To publish it, run: ./publish.sh <mod_id>
```

Unpublished edits are differences between a baseline and the submodule's working tree, committed or not, including new untracked files. `*.md`, `.gitignore`, `.gitattributes` and the `mod_version` line don't count. The baseline is the version bump that follows an upload (step 5):

- `HEAD`, while `mod_version` differs from the committed one;
- otherwise the last commit that changed `mod_version` and no other counted file than `gradle.properties`.

A mod with no such commit counts as never published, so it is always reported.

### Steps

1. If `JAVA_HOME` is unset, it uses Gradle's downloaded JDK 17 (`~/.gradle/jdks/*17*`). Failing that, it uses an installed JDK 21 (`/usr/libexec/java_home -v 21`). Gradle 8.8 can't compile build scripts on JDK 22+.
2. For each mod, it clears `build/libs` and runs `./gradlew build` (plus `jarJar` if the mod's build uses `jarJar.enable()`). It deletes that mod's `mods/<mod_id>-<version>.jar` files and copies the new jar in as `mods/<mod_id>-<mod_version>.jar` (the `-all` build for jarJar mods).
3. For each pack, it runs `packZip` through the mod template's Gradle wrapper, writing `tools/scripts/publish/build/libs/<pack>-<pack_version>.zip` with `pack.mcmeta` at the root. `pack.properties`, `CHANGELOG.md` and `.DS_Store` are left out. The instance keeps using the folder.
4. `publishCurseForge` runs only when a `curseforge_project_id` and a token are set (`CURSEFORGE_TOKEN`, or `curseforge_token=` in `~/.gradle/gradle.properties`), and for mods, when the build has that task. Otherwise it prints why nothing was uploaded.
5. After a successful upload, it bumps `mod_version` or `pack_version`: the last number before any `-<minecraft>` suffix goes up by one (`1.0.0` → `1.0.1`, `2.12-1.20.1` → `2.13-1.20.1`). Anything not uploaded keeps its version.
6. It stops at the first failure.

An upload is named `<name> <version>` and marked for Minecraft 1.20.1, with `CHANGELOG.md` as its notes. Mods are also marked Forge, Java 17, client and server.

A CurseForge project page, including its description, logo and license, is set up on the website; the upload doesn't send the README as the description.

## Config / tunables

| Key | File | Default | Effect |
| --- | --- | --- | --- |
| `curseforge_project_id` | `mod-src/<mod>/gradle.properties`, `<pack>/pack.properties` | empty | Required for upload. Built but not uploaded while this is empty. |
| `curseforge_release_type` | same | `release` | `release`, `beta` or `alpha` |
| `mod_version`, `pack_version` | same | per project | Uploaded as-is, then bumped by the command. Change it by hand for a bigger version jump. |
| `pack_name` | `<pack>/pack.properties` | per pack | Upload display name |

## Changes

- 2026-12-29 (template): moved the shared pack Gradle project from `python/` to `tools/scripts/publish/`, since it isn't Python. Pack zips are now written to `tools/scripts/publish/build/libs/`. No change to what is zipped or uploaded. Tested by building both starter packs with `publish.sh`; no upload was run.
- 2026-12-29 (template): the version bump after an upload works with GNU sed too (Git Bash, Linux). It used `sed -i ''`, which is macOS syntax, so the script stopped after the upload. Tested with macOS sed on copies of the properties files, without an upload; not run with GNU sed.
- __DATE__: Created from the modpack template. Not yet tested in this instance.

## Gotchas

- On Windows, run `publish.sh` in Git Bash. Untested there.
- A version bump in a submodule mod is made in that mod's repo. Commit it there on its own, then see [submodules](submodules.md). A bump committed together with source changes isn't recognised as a publish, so the mod keeps being reported as updated.
- The reverse also holds: a bump committed on its own by hand looks like a publish, and hides the edits before it. Bump by hand in the same commit as a source change.
- Never commit the token. It is read only from the environment or the user-level `~/.gradle/gradle.properties`.
- A new in-house pack is published only once it has a `pack.properties`; give it a `README.md` and `CHANGELOG.md` too.
- Don't put a published pack zip in `datapacks/` or `resourcepacks/` next to its folder: both would load.
- A run with no names rebuilds every mod that isn't a submodule.
- Every mod build rewrites the jars in `mods/`. The contents stay the same, but zip timestamps differ, so git shows them as modified. Restore them (`git checkout -- mods/<jar>`) when the mod didn't actually change.
