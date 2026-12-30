# __PACK_NAME__

Development instance of the **__PACK_NAME__** modpack. __PACK_DESCRIPTION__ Minecraft 1.20.1, Forge __FORGE_VERSION__. Changes: [CHANGELOG.md](CHANGELOG.md).

## Repository layout

| Path | What it is |
| --- | --- |
| `mod-src/` | Source for our own Forge mods: `__PACK_ID__` (core) and `packfinder` (a [submodule](docs/features/submodules.md)). New mods start from `mod-src/_template/new-mod.sh`; ones useful beyond this pack can be [submodules](docs/features/submodules.md) with their own repos. Built jars go to `mods/`. |
| `config/`, `defaultconfigs/` | Mod configs, and server config defaults copied into new worlds. |
| `datapacks/`, `resourcepacks/` | Every pack here is always loaded, by [packfinder](docs/features/packfinder.md) (priority in `config/packfinder/`). All custom data lives in `datapacks/__PACK_ID___*`. |
| `python/` | Python helper and generator scripts, one folder per area (none yet). See [docs/feature-map.md](docs/feature-map.md) for what each belongs to. |
| `tools/` | Rust apps (`fetch`, `generate_instance`, `run_pack`), and shell and Gradle helpers in `scripts/<area>/` (`publish/`). |
| `run-pack.sh` | Launch the instance from the shell, headless smoke tests, commands in the running world. See [docs/features/run-pack.md](docs/features/run-pack.md). |
| `fetch.sh`, `mods.json` | Mod, resource pack and shader pack manifest, and the script that downloads and verifies `mods/`, `resourcepacks/` and `shaderpacks/` from it. See [docs/features/fetch.md](docs/features/fetch.md). |
| `generate-instance.sh` | Write `minecraftinstance.json` for a clone that wasn't created in the CurseForge app. See [docs/features/instance-file.md](docs/features/instance-file.md). |
| `publish.sh` | Build and upload our mods and packs to CurseForge. See [docs/features/mod-publishing.md](docs/features/mod-publishing.md). |
| `update-pointers.sh`, `.gitmodules` | Record new commits of submodule mods. See [docs/features/submodules.md](docs/features/submodules.md). |
| `mods/`, `resourcepacks/`, `shaderpacks/` | Shipped binaries. In `mods/`, only our own and a few third-party jars are tracked; the rest are fetched. |
| `docs/` | Contributor/backend docs. See [docs/README.md](docs/README.md). |
| `CHANGELOG.md` | Release notes, newest first. |
| `THIRD_PARTY_NOTICES.md` | Licenses of the third-party jars tracked in git. |

For a full map of every custom file and the feature it belongs to, see **[docs/feature-map.md](docs/feature-map.md)**.

Not tracked (see [.gitignore](.gitignore)): worlds, logs, crash dumps, launcher state, build output.

## Getting started

> **Windows:** run the `.sh` scripts in [Git Bash](https://git-scm.com/downloads/win) (included with Git for Windows), not PowerShell or Command Prompt. The scripts are untested on Windows; see the [run-pack gotchas](docs/features/run-pack.md#gotchas) before using `run-pack.sh`. `new-mod.sh` also needs `python3` on PATH.

1. Clone the repo with its submodules (`git clone --recurse-submodules`) into a CurseForge instance folder (the repo root is the instance root). Then run the [one-time git setup](docs/features/submodules.md#setting-up-a-clone).
2. Run `./fetch.sh` to download the mods, resource packs and shader packs (needs [Rust](https://rustup.rs); it walks you through the few manual downloads). Run it again after a pull that changes `mods.json`.
3. If the folder has no `minecraftinstance.json` (it wasn't created in the CurseForge app), run `./generate-instance.sh` and restart the app. See [docs/features/instance-file.md](docs/features/instance-file.md).
4. Launch the instance with Forge __FORGE_VERSION__ on Minecraft 1.20.1.
5. Edit configs, datapacks or resource packs, then reload (`/reload` for datapacks, F3+T for resource packs) and test. Mod code changes need a rebuild (below) and a restart.

Building one of our own mods (needs JDK 17 or 21; the jar is copied into `mods/`):

```sh
cd mod-src/<mod_id> && ./gradlew build
```

Build and publish our mods and packs to CurseForge: `./publish.sh` (see [docs/features/mod-publishing.md](docs/features/mod-publishing.md)).

## Workflow

- We commit directly to `main`; branches and PRs are optional.
- Pull before starting and before pushing. Never force-push shared work.
- Tell the team before changing shared configs, mod lists, or assets someone else is editing.
- Before marking work done: launch the instance, check the feature, and check for new errors.

Contributors (people and agents): read [AGENTS.md](AGENTS.md) for the documentation and commit rules.
