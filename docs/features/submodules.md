# submodules

A mod that is useful beyond __PACK_NAME__ can have its own repo, mounted here as a git submodule. This repo records one commit of it; `./update-pointers.sh` moves that record. [packfinder](packfinder.md) is one.

## Files

- `.gitmodules`: the list of submodules, with each one's path, URL and branch (`main`).
- `update-pointers.sh`: commits the new submodule commits here.
- `mod-src/_template/new-mod.sh`: `--standalone` creates a mod in its own repo ([mod-template](mod-template.md#standalone-mods)).
- `publish.sh`: skips submodule mods unless named, and reports updated ones ([mod-publishing](mod-publishing.md#submodule-mods)).

## Criteria

A mod may be a submodule only if it meets **both**:

1. It does not depend on a core mod specific to this modpack. No `mods.toml` dependency, compile path or import points at `__PACK_ID__`, directly or through another mod.
2. It has use cases outside this modpack.

Any other mod stays a plain folder in `mod-src/`. If a submodule mod stops meeting either one, move it back into this repo.

Submodule mods skip the `__PACK_ID___` prefix: the mod id, folder, repo and jar are all named without it.

## How it works

A submodule sits at the usual `mod-src/<mod_id>/` path, so builds, `publish.sh` and the [feature map](../feature-map.md) treat it like any other mod. This repo stores its URL and a commit hash (the pointer), not its files.

These stay in this repo: the built jar in `mods/` (with its `!mods/<mod_id>-*.jar` line in `.gitignore`), the feature doc in `docs/features/`, the top-level `CHANGELOG.md`, and the mod's configs and datapacks. The mod repo has the source, its own `README.md`, `CHANGELOG.md`, `.gitignore` and `.gitattributes`.

### Setting up a clone

```sh
git clone --recurse-submodules <repo-url>
git config submodule.recurse true             # pull and checkout update submodules too
git config push.recurseSubmodules check       # refuse to push pointers to unpushed commits
```

In an existing clone, and after a pull that adds a submodule: `git submodule update --init --recursive`.

### Adding a new submodule mod

1. Check the [criteria](#criteria).
2. `./mod-src/_template/new-mod.sh <mod_id> "<Mod Name>" "<description>" --standalone` ([mod-template](mod-template.md#standalone-mods)).
3. Write the code and the feature doc, then build.
4. Commit in `mod-src/<mod_id>/`.
5. Back in the instance root, run `./fetch.sh --generate` to list the new jar ([fetch](fetch.md)), then `git add .gitignore mods.json docs/ CHANGELOG.md`.
6. `./update-pointers.sh --push -m "<feature-name>: add standalone mod" <mod_id>`.

### Changing a submodule mod

1. `cd mod-src/<mod_id>`. If `git status` says `HEAD detached`, run `git switch main && git pull` (updating a submodule checks out a bare commit).
2. Edit, build (`./gradlew build` puts the jar in `mods/`) and test.
3. Commit in that folder, with the feature name as prefix.
4. Back in the instance root, stage the docs and changelog: `git add docs/features/<feature-name>.md CHANGELOG.md`.
5. `./update-pointers.sh --push <mod_id>`.

### update-pointers.sh

```
./update-pointers.sh [--push] [--dry-run] [-m "<message>"] [submodule name or path...]
```

It makes one commit here containing the moved pointers, each moved mod's changed jar (`mods/<mod_id>-<version>.jar`) and **everything already staged**. With no names, it takes every submodule that has moved. It never pushes this repo.

- The message is the mod commit's message. `-m` is required for a new submodule, when several submodules moved, or when one moved by several commits.
- It stops, before changing anything, if a submodule commit isn't on its remote (`--push` pushes it to the branch in `.gitmodules`), is behind that branch, or doesn't contain the recorded commit. The last case usually means a pull without `git submodule update`.
- It warns about uncommitted changes in a submodule (not included) and about an unchanged jar.
- It stages everything before it pushes, so a failure to stage pushes nothing. The old jar of a version bump may already be staged as deleted.
- `--dry-run` shows the commit's contents and pushes and commits nothing. It does fetch in the submodules.
- A newly added submodule counts as moved until it is committed here.

### Moving an existing mod to its own repo

The mod must meet the [criteria](#criteria). If its id starts with `__PACK_ID___`, rename it first and commit that: folder, `mod_id`, Java package, asset and data namespaces, and jar name. The rename changes registry IDs, so existing worlds lose the mod's blocks, items and entities unless the mod remaps them. Check the mod's license before making it public.

```sh
m=<mod_id>
gh repo create <owner>/$m --public            # or --private
git subtree split --prefix=mod-src/$m -b split-$m
git push https://github.com/<owner>/$m.git split-$m:main
git rm -r --cached mod-src/$m
mv mod-src/$m ../$m-old                       # holds the ignored build output
git submodule add -b main https://github.com/<owner>/$m.git mod-src/$m
git branch -D split-$m
```

Then:

- In the mod repo, add a `.gitignore` (`.DS_Store`, `.idea/`, `*.iml`, `build/`, `.gradle/`, `bin/`, `out/`, `run/`), because this repo's ignore rules don't reach into a submodule. Add a `.gitattributes` that keeps `gradlew` and `*.sh` on LF line endings.
- In the mod repo, guard `copyJarToMods` in `build.gradle` as the template does, and remove __PACK_NAME__ references that don't belong in a standalone mod's README.
- In this repo, add `!mods/<mod_id>-*.jar` to `.gitignore`, and update the mod's feature doc and feature-map row.

## Config / tunables

| Key | File | Default | Effect |
| --- | --- | --- | --- |
| `submodule.<path>.branch` | `.gitmodules` | `main` | Branch `--push` pushes to |
| `submodule.recurse` | clone's git config | unset (set it to `true`) | `pull` and `checkout` update submodules |
| `push.recurseSubmodules` | clone's git config | unset (set it to `check`) | Blocks pushing a pointer to an unpushed commit |

## Changes

- __DATE__: Created from the modpack template. Not yet tested in this instance.
- 2026-12-11 (template): `update-pointers.sh` no longer fails on an old jar whose deletion is already staged (it used to push, then stop at `git add` with `pathspec ... did not match`), and it stages before pushing. Tested in scratch repos with a local bare remote: the old script reproduced the failure; the fixed one committed pointer and both jars with the deletion staged and unstaged.

## Gotchas

- Nothing verifies the criteria automatically. `new-mod.sh --standalone` shows them and asks for confirmation.
- A commit from before a mod moved can't be checked out while the submodule is checked out (`untracked working tree files would be overwritten`). Run `git submodule deinit --all` first, and `git submodule update --init` after returning to `main`. `deinit` removes the submodule folders, including build output, and refuses if they have uncommitted changes.
- A new jar file name (version bump) also needs `./fetch.sh --generate`; stage `mods.json` before running `update-pointers.sh` ([fetch](fetch.md)).
- `./publish.sh <mod_id>` bumps `mod_version` inside the submodule after an upload. Commit that change there on its own ([why](mod-publishing.md#gotchas)) and run `update-pointers.sh --push`.
- Download ZIP on GitHub leaves submodule folders empty.
