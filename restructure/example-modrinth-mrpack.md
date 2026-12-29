# Example: a Modrinth `.mrpack` (keo optimized)

[keo optimized](https://modrinth.com/modpack/keo-optimized) 2.0.0 (CC0-1.0) restructured with the [workflow](README.md), path B. Rehearsed on 2026-11-29 in a scratch folder.

**State of the rehearsal:** the repo is built and 31 mods download and verify. 14 bundled jars still need a download source, and **the pack was not launched**.

## Starting point

An `.mrpack` is a zip with no jars of its own for most mods:

```
modrinth.index.json    32 files to download, each with a path, URL, size and SHA-1
overrides/             128 files copied on top of the instance
```

| In `overrides/` | Files | What it is |
| --- | --- | --- |
| `local/` | 65 | Runtime caches, including two jars |
| `config/` | 44 | Settings, with some runtime files among them |
| `mods/` | 14 | Jars bundled directly, not in the index |
| `shaderpacks/` | 1 | Settings file for the shader pack the index downloads |
| `options.txt` | 1 | Player settings defaults |
| `usercache.json`, `usernamecache.json` | 2 | The author's player cache |
| `icon.png` | 1 | Pack icon |

The 32 indexed files are 31 mods and one shader pack. Dependencies: Minecraft 1.20.1, Forge 47.4.10.

## Decisions

| Topic | Decision |
| --- | --- |
| Pack ID | `keo` |
| The `.mrpack` itself | Keep outside the repo |
| Shader pack | Not committed; listed in `mods.json` and downloaded by fetch. At the time of the rehearsal fetch didn't cover shader packs, so the counts below leave it out. |
| `options.txt`, `config/oculus.properties` | Left ignored in the rehearsal. To ship these defaults, track them with `!` lines or use a default-options mod. |
| Bundled jars | Get each from its original source; don't commit them |

## 1. Create the instance

In the CurseForge app, create a custom profile with the index's versions (1.20.1, Forge 47.4.10). That writes `minecraftinstance.json`, which `new-pack.sh`, `fetch` and `run-pack` read. Don't launch it before unpacking, or the game writes files that clash with the overrides.

The rehearsal had no app step. It used a hand-written stand-in:

```json
{"name": "Keo Optimized", "gameVersion": "1.20.1", "baseModLoader": {"name": "forge-47.4.10"}, "allocatedMemory": 4096, "installedAddons": []}
```

## 2. Unpack

From the template folder:

```sh
python3 -I restructure/unpack-mrpack.py keo-optimized.mrpack <instance-dir> --dry-run
python3 -I restructure/unpack-mrpack.py keo-optimized.mrpack <instance-dir>
```

```
keo optimized 1.20.1 2.0.0 (forge 47.4.10, minecraft 1.20.1)
Wrote 32 downloads and 128 override files to <instance-dir>
```

The script checks every download's size and SHA-1, allows only the format's download hosts, rejects paths that leave the instance, and writes nothing if an existing file differs.

## 3. Add the skeleton

```sh
./new-pack.sh <instance-dir> keo "Keo Optimized" --rcon-port 25580 --description "…"
```

No collisions. It ran `git init` and added the packfinder submodule.

## 4. Seed the manifest

`./fetch.sh --generate` normally learns sources from the CurseForge launcher, which knows nothing about unpacked files. It then asks Modrinth by SHA-1. Run straight away, that failed for 15 jars: the 14 bundled ones, and `ruok-forge_1.20.1_Pre-Release_6-1.7.4.jar`. That jar is in the index with a working URL, but Modrinth's public API returns 404 for its project (removed or hidden), so the hash lookup is empty. The CDN still serves the file ([fetch gotchas](../docs/features/fetch.md#gotchas)).

The index already holds what the manifest needs, so copy it in first:

```sh
python3 -I restructure/unpack-mrpack.py keo-optimized.mrpack <instance-dir> --manifest
```

```
Added 31 entries to <instance-dir>/mods.json. Now run ./fetch.sh --generate there.
```

`--generate` keeps an entry whose file name and SHA-1 still match.

## 5. Build and generate

```sh
cd <instance-dir>
(cd mod-src/keo && JAVA_HOME=$(/usr/libexec/java_home -v 21) ./gradlew build)
./fetch.sh --generate
```

It now stops on the 14 bundled jars only and writes nothing until each has a source. Their `META-INF/mods.toml` licenses decide the options:

| Declared license | Jars | Can be committed |
| --- | --- | --- |
| `ARR` (all rights reserved) | `betterchunkloading`, `chunksending`, `connectivity`, `cupboard`, `fastasyncworldsave`, `gpumemleakfix`, `leaky`, `recipeessentials`, `structureessentials` | No |
| MIT, LGPL, GPL3, EPL 2.0 | `alltheleaks`, `KryptonReforged`, `limitedchunks`, `modfixer` | Yes, with a `THIRD_PARTY_NOTICES.md` row and the license's terms met |
| No `mods.toml`; has a `LICENSE` file | `harichunk` | Read the file first |

For each jar, install the same version through the CurseForge app, or write a `manual` entry pointing at the page it came from ([step 4 of the workflow](README.md#4-manifest-and-untracking)). Check that the pack's author was allowed to bundle it.

The rehearsal could not do that, so it **moved the 14 jars out of `mods/`**, generated, and moved them back:

```
+ mods/keo-1.0.0.jar (Repo)
mods: 33 files (0 curseforge, 31 modrinth, 0 manual, 2 repo)
```

The real pack's manifest must list all 47 jars. `./fetch.sh --check` can't pass until it does.

## 6. Ignore rules and docs

`git check-ignore` confirmed that the new `.gitignore` leaves out the shader pack's zip, `local/`, both user caches, `options.txt`, and `config/fml.toml`, `config/oculus.properties` and `config/embeddium-fingerprint.json`. `icon.png` and the shader pack's `.zip.txt` settings file are not ignored: keep or delete them. (The template didn't ignore shader zips at the time of the rehearsal, which added that line by hand.)

Not done in the rehearsal: reading through the other configs for runtime files, filling in the docs (step 6 of the workflow), and the first commit.

## Result

| Check | Result |
| --- | --- |
| Unpack: 31 mods and 1 shader pack downloaded and verified | Pass |
| Rerunning the unpack changes nothing | Pass |
| A pack with an `overrides/../` path is rejected | Pass |
| Core mod build | Pass |
| `./fetch.sh` into an empty folder with an empty cache | 31 downloaded; those and the 2 tracked jars match the originals |
| All 47 jars have a source | **No**: 14 outstanding |
| Launch and join a world | **Not run** |

To finish: resolve the 14 jars, check where they came from, then run `./run-pack.sh --headless --until 'Sound engine started'`, create a world, and join it (an `.mrpack` ships none).
