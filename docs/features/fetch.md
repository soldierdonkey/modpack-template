# fetch

`./fetch.sh` fills `mods/`, `resourcepacks/` and `shaderpacks/` from the tracked manifest `mods.json` and verifies every third-party file by SHA-1. `./fetch.sh --generate` rewrites the manifest. Only the `repo` files are tracked in git; `.gitignore` ignores every other jar in `mods/` and zip in `resourcepacks/` and `shaderpacks/`.

## Files

- `THIRD_PARTY_NOTICES.md`: license notice for the third-party jars tracked in git.
- `.gitignore`: ignores `mods/*.jar`, `resourcepacks/*.zip` and `shaderpacks/*.zip`, with a `!` line for each `repo` file (own mods by pattern).
- `fetch.sh`: wrapper. Builds the tool with cargo and sets `FETCH_GAME_DIR` to the instance root.
- `mods.json`: the manifest, one entry per shipped jar (`mods`), resource pack zip (`resourcepacks`) and shader pack zip (`shaderpacks`). A missing pack list counts as empty.
- `tools/fetch/Cargo.toml`, `tools/fetch/Cargo.lock`: Rust crate.
- `tools/fetch/src/main.rs`: options.
- `tools/fetch/src/manifest.rs`: manifest format, validation, hashing.
- `tools/fetch/src/generate.rs`: `--generate`.
- `tools/fetch/src/fetch.rs`: fetching, `--check`, manual download watching.

## How it works

```
./fetch.sh              # download missing mods, resource packs and shader packs, and verify
./fetch.sh --check      # report drift, change nothing, exit 1 if out of sync
./fetch.sh --generate   # after adding, updating or removing a mod, resource pack or shader pack
```

Run `./fetch.sh` after cloning, and after any pull that changes `mods.json`. After changing mods, resource packs or shader packs in the CurseForge app, run `--generate`, read the `+`/`~`/`-` lines and commit `mods.json`.

All three lists work the same way. For resource packs:

- Only `.zip` files directly in `resourcepacks/` are listed. Pack folders (`__PACK_ID___assets`) are tracked in git.
- `datapacks/` isn't covered; every pack there is our own.
- A new or renamed pack may also need its line in `config/packfinder/resourcepack_order.json` ([packfinder](packfinder.md)).

For shader packs:

- Only `.zip` files directly in `shaderpacks/` are listed. An unzipped shader folder is neither listed nor ignored by git.
- fetch only puts the file in place. Using it needs a shader mod (Oculus on Forge), and each player picks the shader in game; the choice is stored in `config/oculus.properties`, which is not tracked.
- `--generate` lists every zip in the folder, including shaders you only installed for yourself. Name those in `.gitignore` (`shaderpacks/<file>`) to leave them out.

### Sources

| `source` | Where the file comes from | Set by `--generate` when |
| --- | --- | --- |
| `curseforge` | CurseForge CDN `url` | the launcher data matches the jar and `allowModDistribution` is not false |
| `modrinth` | Modrinth CDN `url` | not `curseforge`, and Modrinth knows the SHA-1 |
| `manual` | the user's browser, from `page` | the author opted out on CurseForge and Modrinth doesn't have the file |
| `repo` | git | the file is `<mod-src folder>-<version>.jar`, or the entry was already `repo` |

To keep any other file in git, set its entry to `{"file": "...", "source": "repo"}`; regeneration preserves it. Also add `!mods/<file>`, `!resourcepacks/<file>` or `!shaderpacks/<file>` to `.gitignore`; `--generate` warns about a `repo` file that is still ignored. Only do this when the jar's license allows redistribution. [THIRD_PARTY_NOTICES.md](../../THIRD_PARTY_NOTICES.md) carries the license notice; add or remove a row there when a third-party `repo` file changes.

### Generate

Reads the jars in `mods/`, the zips in `resourcepacks/` and `shaderpacks/`, and `minecraftinstance.json` (untracked, written by the CurseForge app). An existing entry with the same file name and SHA-1 is kept as it is, so a clone whose launcher data is incomplete doesn't lose sources. Files that `.gitignore` names individually (`mods/<name>.jar`, `shaderpacks/<name>.zip`) are left out. A file with no source stops the run without writing. The Modrinth lookup (`/v2/version_files`) sends only SHA-1 hashes.

### Fetch

1. Files with the right size and SHA-1 are skipped and copied into the cache (`~/.cache/__PACK_ID__-mods/<sha1>.jar` or `.zip`, or `FETCH_CACHE`).
2. Missing or differing jars come from the cache, else are downloaded (8 at a time, 3 attempts) and verified before they replace anything.
3. Manual entries: the tool lists the pages, offers to open them, then checks `--downloads` (default `~/Downloads`) and the target folders every second for a `.jar` or `.zip` with a matching size and SHA-1. The file name doesn't matter. Without a terminal, or with `--no-wait`, it lists them and exits 1.
4. `repo` entries are only checked for presence, because local rebuilds change their bytes.

A differing file, or one that is no longer listed but matches what the tool recorded in `.cache/fetch/installed.json`, is moved to `.cache/fetch/replaced/` (packs under `replaced/resourcepacks/` and `replaced/shaderpacks/`). Other unlisted files only produce a warning.

## Config / tunables

| Key | File | Default | Effect |
| --- | --- | --- | --- |
| `--downloads <dir>` | command line | `~/Downloads` | Folder watched for manual downloads |
| `--no-open` | command line | off | Don't offer to open pages |
| `--no-wait` | command line | off | Don't watch for manual downloads |
| `FETCH_CACHE` | environment | `~/.cache/__PACK_ID__-mods` | Download cache |

## Changes

- __DATE__: Created from the modpack template. Not yet tested in this instance.

## Gotchas

- A new own mod whose id doesn't start with `__PACK_ID__` needs its own `!mods/<id>-*.jar` line in `.gitignore`. `new-mod.sh --standalone` adds it ([mod-template](mod-template.md#standalone-mods)).
- Nothing runs this automatically (not `run-pack.sh`, not a git hook, not the CurseForge app).
- The first removal of an old jar needs a previous fetch run on that machine; before that it is only reported as unlisted.
- Updating a shader pack usually changes its file name. Players who had the old one selected must select the new one, and their settings for it (`shaderpacks/<file>.txt`) don't carry over.
- `--generate` refuses to empty a list. After removing the last resource pack or shader pack, delete its entry from `mods.json` by hand.
- `--generate` can report `no download source` for a jar whose download URL still works. It finds Modrinth sources only by SHA-1 (`/v2/version_files`), which answers only for what Modrinth's public API shows. If a project was removed or hidden, the lookup is empty although the CDN may still serve the file. A build Modrinth never hosted gives the same result. An entry already in `mods.json` with the same SHA-1 is kept, so a known URL can be added by hand (`source: modrinth` with `url`, `sha1`, `size`), but such a file may disappear, so prefer a version that is still listed.
- Windows is untested. Run the wrapper in Git Bash ([README](../../README.md#getting-started)).
