# Feature map

Every file and folder in this repo that is **custom to __PACK_NAME__**: written or edited by the team, rather than shipped unchanged by a mod. Third-party mod jars and the insides of resource packs are left out on purpose.

Each feature name below (kebab-case) is the name to use for its doc (`docs/features/<feature-name>.md`), its CHANGELOG entries and its commit prefix. See [AGENTS.md](../AGENTS.md).

Paths are repo-relative. `DP/` = `datapacks/`. Logic lives in the __PACK_NAME__ mods (`mod-src/`), data in `datapacks/`. For what each pack and data folder *does* and its file format, see [data-map.md](data-map.md).

---

## Our own mods

| Feature | Source in repo | Jar | Hooked from |
| --- | --- | --- | --- |
| core | `mod-src/__PACK_ID__/` (Java, Gradle, own README/CHANGELOG). Shared code and run-pack's command listener (`remote/`). Other mods and datapacks build on it. | `mods/__PACK_ID__-1.0.0.jar` | none (loaded by Forge) |
| mod-template | `mod-src/_template/` (placeholders + `new-mod.sh`, which uses `tools/new_mod/` (Rust); scaffolds a mod, `--dev` for a dev-only one, `--standalone` for one in its own repo). Not a mod itself, no jar. | none | none |
| submodules | `.gitmodules`, `update-pointers.sh`. Mods with their own repos, mounted under `mod-src/`. Not a mod, no jar. | none | none |
| packfinder | `mod-src/packfinder/` (submodule; Java). Loads every pack in `resourcepacks/` and `datapacks/`. | `mods/packfinder-1.4.0.jar` | none (loaded by Forge); order in `config/packfinder/` |
| mod-publishing | `publish.sh` (builds and uploads every `mod-src/` mod and in-house pack with a `curseforge_project_id`), `tools/scripts/publish/` (zips packs), `pack.properties`, `README.md` and `CHANGELOG.md` in each `__PACK_ID___*` pack. Not a mod, no jar. | none | `curseforge_project_id` in `mod-src/<mod>/gradle.properties` and `<pack>/pack.properties` |

## Mechanics

| Feature | Path | What it does |
| --- | --- | --- |
| core | `DP/__PACK_ID___core/` | Starter datapack: data and tuning the core mod reads. |

## Configs and tooling

| Feature | Path | What it does |
| --- | --- | --- |
| fetch | `fetch.sh`, `mods.json`, `tools/fetch/` (Rust), `THIRD_PARTY_NOTICES.md` | Downloads and verifies `mods/`, `resourcepacks/` and `shaderpacks/` from the manifest; `--generate` rewrites it. |
| instance-file | `generate-instance.sh`, `tools/generate_instance/` (Rust) | Writes `minecraftinstance.json` for a clone that wasn't created in the CurseForge app. |
| resource-packs | `resourcepacks/`, `resourcepacks/__PACK_ID___assets/`, `config/packfinder/resourcepack_order.json` | Third-party resource packs and the in-house assets pack. |
| mod-configs | `config/`, `defaultconfigs/`, `config/packfinder/` | Mod settings, pack load order. |
| run-pack | `run-pack.sh`, `tools/run_pack/` (Rust), `mod-src/__PACK_ID__/.../remote/` (listener) | Launches the client from the shell (offline), runs `--headless` smoke tests (AGENTS.md rule 7), and runs commands in its single-player world (`--send`/`--console`/`--run`). |
| agent-commands | `.claude/skills/`, `.claude/settings.json`, `AGENTS.md`, `CLAUDE.md` | Contributor rules, and Claude Code skills (`/resolve`, `/quick-complete`, `/detailed-complete`, `/bulk-todo`, `/review-todo`). |

## Research notes

None yet. Notes go in [audits/](audits/), one line each here.
