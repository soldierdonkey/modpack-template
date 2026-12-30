# Restructuring an existing modpack

How to move a modpack that already exists into this template's layout. For a pack with no content yet, use [TEMPLATE.md](../TEMPLATE.md) instead.

The goal of a restructure is **the same game in a new layout**. Don't update mods, rewrite scripts or rebalance anything along the way. Record those as todos in the new repo.

## Worked examples

| Example | Starting point | Covers |
| --- | --- | --- |
| [CurseForge instance repo](example-curseforge-instance.md) | A git repo made straight from a CurseForge instance, with jars, worlds and logs committed | Merging into an existing repo, untracking files, replacing Paxi, moving a generator that the game reads |
| [Modrinth `.mrpack`](example-modrinth-mrpack.md) | One export file: a download index plus `overrides/`, no repo | Building the instance, seeding `mods.json`, bundled jars with no download source |

## Pick a path

| You have | Path | Skeleton goes in by |
| --- | --- | --- |
| A git repo of the instance | **A** | Generating it in a staging folder and merging |
| A CurseForge instance with no git | **B** | Running `new-pack.sh` on the instance folder |
| A CurseForge export zip (`manifest.json` + `overrides/`) | **B** | Import it in the CurseForge app first, which makes an instance |
| A Modrinth `.mrpack` | **B** | Create an empty instance and unpack into it ([`unpack-mrpack.py`](unpack-mrpack.py)) |

The template only supports Minecraft 1.20.1 with Forge 47.x. For anything else, read [Fixed choices](../TEMPLATE.md#fixed-choices) before starting. For Fabric, NeoForge or another version, this is a port, not a restructure.

## 0. Prepare

1. Close the game. Work on a **copy** of the instance until the whole workflow has passed once.
2. Path A: commit or stash all local changes, then branch and tag:

   ```sh
   git switch -c restructure
   git tag pre-restructure
   ```

3. **Record a baseline** so you can prove nothing changed. Launch the old pack into a throwaway world and save `logs/latest.log` (and `logs/kubejs/` if present) outside the repo. Note whether the world loads, the number of `/ERROR]` lines, and any counts the pack's own scripts log (items registered, recipes added).

   [run-pack](../docs/features/run-pack.md) can do this before the old pack has it. Generate the staging skeleton (step 2), then:

   ```sh
   cargo build --release --manifest-path "$STAGE/tools/run_pack/Cargo.toml"
   RUN_PACK_GAME_DIR="$PACK" "$STAGE/tools/run_pack/target/release/run-pack" --headless --world "<throwaway save>"
   ```

   A launch runs every jar in `mods/`. For a pack you didn't build, check where its jars come from first.

## 1. Inventory

Give every file in the instance a destination before moving anything. List what exists and, for path A, what is tracked:

```sh
ls -a
git ls-files | awk -F/ '{print (NF>1 ? $1 "/" : $1)}' | sort | uniq -c | sort -rn
grep -rn "<folder you plan to move>" kubejs config python tools    # who reads it?
```

| Found | Goes to | Notes |
| --- | --- | --- |
| Third-party `mods/*.jar`, `resourcepacks/*.zip`, `shaderpacks/*.zip` | Untracked, listed in `mods.json` | [fetch](../docs/features/fetch.md). A jar with no download source is tracked only if its license allows it. |
| Your own mod jars and sources | `mod-src/<mod_id>/`, jar tracked in `mods/` | Jars named `<mod_id>-<version>.jar` are recognised as yours. |
| Global datapacks (Paxi, Open Loader, KubeJS `data/`, …) | `datapacks/<pack_id>_<area>/` | [packfinder](../docs/features/packfinder.md) replaces the loader mod. |
| Global resource packs of your own | `resourcepacks/<pack_id>_<area>/` | Add them to `config/packfinder/resourcepack_order.json`. |
| Python generators and helper scripts | `python/<area>/` | Shell and Gradle helpers go in `tools/scripts/<area>/`, Rust apps in `tools/<name>/`. |
| KubeJS or CraftTweaker scripts | Stay where the mod reads them | The template wants logic in mods. Write down the exception and add a todo. |
| Settings in `config/`, `defaultconfigs/` | Stay, tracked | |
| Worlds, logs, crash reports, screenshots, caches, launcher files, per-player files | Untracked | Covered by the template's `.gitignore`. |
| Player defaults (root `options.txt`, `config/oculus.properties`) | Decide | The template ignores both, so a shipped default would be lost. |

Decide these with the pack's owner before step 2:

- **Pack ID** (lowercase, digits, underscores). Use the namespace the pack's content already uses. Changing a namespace breaks existing worlds.
- **Git history** (path A): keep it (default), or start fresh. Untracking files doesn't shrink history. Rewriting it needs a force push and a new clone for everyone.
- **Tracked test worlds**: untrack (default) or keep with a `!` line.
- **Who else has a clone** (path A): see the warning in step 4.

## 2. Add the skeleton

> **Windows:** run the commands in this guide in Git Bash ([limits](../README.md#getting-started)). It doesn't include `rsync`, which path A uses, so install that separately.

**Path B** (no git repo): run `new-pack.sh` on the instance folder, from the template.

```sh
./new-pack.sh <instance-dir> <pack_id> "<Pack Name>" --rcon-port <free port>
```

If it lists files that already exist, nothing was copied. Move them aside, run it again, then merge them by hand.

**Path A** (existing repo): `new-pack.sh` refuses a git repo, so generate into an empty staging folder and merge. `$PACK` is the pack's repo.

```sh
./new-pack.sh "$STAGE" <pack_id> "<Pack Name>" --forge <version> --rcon-port <port> --no-git
# 1. What collides? rsync below keeps the pack's copy of each of these, silently.
(cd "$STAGE" && find . -type f) | while read -r f; do [ -e "$PACK/$f" ] && echo "$f"; done
# 2. Copy everything else. --exclude=target skips build output if you built run-pack for the baseline.
rsync -a --ignore-existing --exclude=target/ "$STAGE"/ "$PACK"/
# 3. In $PACK, add the submodules with the three git commands new-pack.sh printed.
```

`--forge` is needed because the staging folder has no `minecraftinstance.json`. Don't pick an `--rcon-port` another instance uses ([TEMPLATE.md](../TEMPLATE.md#placeholders)).

## 3. Merge the collisions

| File | How to merge |
| --- | --- |
| `.gitignore` | Start from the template's file, then add the pack's own lines (below). |
| `README.md`, `CHANGELOG.md` | Template structure, pack's content. Keep old release notes. |
| `AGENTS.md`, `CLAUDE.md` | Template rules, then the pack's own conventions and exceptions. |
| `.gitattributes` | Keep both sets of lines. |
| `.claude/settings.json` | Merge the permission lists. |
| Anything in `docs/`, `tools/`, `python/`, `publish.sh` | Rename the pack's file if it does something different; otherwise replace it. |

For `.gitignore` in path A:

```sh
cp .gitignore /tmp/gitignore.old
cp "$STAGE/.gitignore" .gitignore
# lines only the old file had: re-add the ones that still make sense
comm -23 <(grep -v '^#' /tmp/gitignore.old | grep . | sort -u) <(grep -v '^#' .gitignore | grep . | sort -u)
```

Put jars and pack zips that must not ship under `# ---- Mods, resource packs and shader packs not shipped with the pack ----`, one path per line: `./fetch.sh --generate` leaves those out of `mods.json`.

## 4. Manifest and untracking

1. Build the core mod (needs JDK 17 or 21): `cd mod-src/<pack_id> && ./gradlew build`.
2. `./fetch.sh --generate`. It reads `minecraftinstance.json` and asks Modrinth about the rest. If it reports `no download source for: …`, it wrote nothing. For each file, in order of preference:
   1. Install the same version through the CurseForge app.
   2. Add a `manual` entry (`file`, `sha1`, `size`, `page`) by hand ([sources](../docs/features/fetch.md#sources)).
   3. Add a `repo` entry and a `!mods/<file>` line in `.gitignore`, **only if the license allows redistribution**, with a row in `THIRD_PARTY_NOTICES.md`.
3. List what is tracked but now ignored, and **read the list**. A pattern without a leading `/` matches at any depth, so it can catch a real setting: `options.txt` would also match `config/fancymenu/options.txt`.

   ```sh
   git ls-files -ci --exclude-standard
   ```

4. Fix `.gitignore` until the list holds only files that should go, then untrack them. They stay on your disk.

   ```sh
   git ls-files -ci --exclude-standard -z | xargs -0 git rm -q --cached --
   ```

5. Check the other direction: `git status --untracked-files=all` shows what would be added. Ignore any runtime files in it.

> **Warn everyone with a clone (path A).** Pulling this change **deletes** the untracked files from their working copy, including worlds and `options.txt` if those were tracked. They should copy the instance first, then run `./fetch.sh` after pulling.

## 5. Move custom content

Do one move per commit, and search for the old path before and after.

- **Global datapacks and resource packs:** `git mv` them into `datapacks/` and `resourcepacks/`. Copy any load order into `config/packfinder/datapack_order.json` or `resourcepack_order.json` (lowest priority first; check the result in game). Then remove the old loader mod, and any library only it used, through the CurseForge app, and rerun `./fetch.sh --generate`.
- **Pack metadata:** give every pack of your own a `README.md`, `CHANGELOG.md` and `pack.properties` ([mod-publishing](../docs/features/mod-publishing.md)). Copy them from `datapacks/<pack_id>_core/` and change the names.
- **Generators:** `git mv` into `python/<area>/`. Then update every relative root, output path, image path, script that reads the folder, and ignore rule. Recreate any virtualenv inside it. Run the generator and compare its output with the old files.
- **Mod sources:** move each into `mod-src/<mod_id>/` and check that its build copies the jar into `mods/` ([mod-template](../docs/features/mod-template.md)). A mod useful outside the pack can be a [submodule](../docs/features/submodules.md).

## 6. Write the docs

The skeleton's docs describe an empty pack. In the same commits as the changes ([AGENTS.md](../AGENTS.md)):

- One `docs/features/<feature-name>.md` per feature, with its **Files** section.
- A row for each in `docs/feature-map.md`, `docs/README.md` and, for data, `docs/data-map.md`.
- The TODOs in `README.md` and the starter packs, and the "Not yet tested" line in each template doc's Changes.
- A `docs/TODO.md` entry for every exception left behind (scripts to port, jars without a source).

## 7. Verify

| Check | Command | Passes when |
| --- | --- | --- |
| Nothing tracked is ignored | `git ls-files -ci --exclude-standard` | Empty |
| Manifest matches the disk | `./fetch.sh --check` | Exit 0 |
| A new clone is complete | `git clone --recurse-submodules <repo> <empty-dir>`, then there `FETCH_CACHE=<empty-dir> ./fetch.sh` | Every jar arrives and matches the original |
| No old paths remain | `grep -rn "<old path>" .` | Only history notes |
| The game is unchanged | `./run-pack.sh --headless --world "<throwaway save>"` on a fresh copy of the baseline world | Loads, joins, and matches the baseline's errors and counts |
| Packs load | add `--run "datapack list enabled"` | Every pack of yours is listed |

An `.mrpack` or a new instance may have no world: use `--until 'Sound engine started'`, then create a world and join it by hand.

## Commit order

Prefix each message with the feature name.

1. `general: add the modpack template skeleton`
2. `fetch: list mods in mods.json and stop tracking runtime files`
3. One commit per move from step 5, such as `packfinder: replace Paxi`
4. Docs travel with their commits.

Push, or merge into `main`, only after step 7 passes and the team knows about the warning in step 4.
